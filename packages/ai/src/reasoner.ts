/**
 * `TextReasoner` over OpenRouter (CONVENTIONS §5): every LLM text call goes through
 * `generateStructured(task, languageContext, prompt, schema)`. The Zod schema is converted to JSON schema for
 * `response_format`, the reply is validated with Zod, one repair retry is attempted on schema failure, and an
 * `ai_requests`-style record is emitted to an injectable sink for each attempt.
 */
import { z } from 'zod';
import type { AiTaskName, LanguageContext, Prompt, TextReasoner, TextReasonerOptions } from '@langquest/contracts';
import { OpenRouterError, type ChatMessage, type OpenRouterClient, type JsonSchemaResponseFormat } from './openrouter/client';
import { wrapOperatorError } from './errors';
import { redactMessages } from './openrouter/redact';
import { ModelProfileRegistry } from './profiles';
import { newId, nowIso } from './util';

/** Mirrors `ai_requests` insert columns (camelCase) — the API maps it to the ledger row. */
export interface AiRequestRecord {
  occurredAt: string;
  userId: string | null;
  enrollmentId: string | null;
  task: AiTaskName;
  provider: string;
  model: string;
  profileId: string | null;
  fallbackIndex: number;
  latencyMs: number | null;
  inputTokens: number | null;
  outputTokens: number | null;
  audioSeconds: number | null;
  estimatedCostUsd: number | null;
  success: boolean;
  errorCode: string | null;
  traceId: string;
  /** Redacted metadata only (template ids, message fingerprints, attempt). */
  redactedLog: Record<string, unknown> | null;
}

export interface AiRequestSink {
  record(entry: AiRequestRecord): void | Promise<void>;
}

/**
 * Who an `ai_requests` row is attributed to. Every field is optional: the default stays pseudonymous
 * (`userId: null`). `profileId` must be the `ai_model_profiles.id` of a DB row (never a package-default id);
 * the reasoner fills it from the resolved profile's `resolvedSource` when the context leaves it undefined.
 */
export interface AiAttribution {
  /** `auth.users.id` of the learner the request was made for; `null` keeps the row pseudonymous. */
  userId?: string | null;
  /** `ai_model_profiles.id` (DB uuid) or `null`; package-default profile ids are never written. */
  profileId?: string | null;
  enrollmentId?: string | null;
}

/** Static context or a per-request resolver (e.g. read from the API request scope). */
export type AiAttributionSource = AiAttribution | (() => AiAttribution | null | undefined);

/** Normalise an attribution source; call-level values override adapter-level ones. */
export function resolveAttribution(source: AiAttributionSource | null | undefined, override?: AiAttribution | null): Required<AiAttribution> {
  const base = (typeof source === 'function' ? source() : source) ?? {};
  const pick = <K extends keyof AiAttribution>(key: K): string | null => override?.[key] !== undefined ? (override[key] ?? null) : (base[key] ?? null);
  return { userId: pick('userId'), profileId: pick('profileId'), enrollmentId: pick('enrollmentId') };
}

/** Collects records in memory (tests, local dev). */
export class MemoryAiRequestSink implements AiRequestSink {
  readonly records: AiRequestRecord[] = [];
  record(entry: AiRequestRecord): void {
    this.records.push(entry);
  }
}

/** When a structured reply is cut off by `max_tokens`, the repair attempt runs with this multiple of the budget… */
export const TRUNCATION_BUDGET_FACTOR = 2;
/** …capped here, so a runaway model never gets an unbounded output budget. */
export const MAX_REPAIR_OUTPUT_TOKENS = 4000;

export class StructuredOutputError extends Error {
  constructor(
    message: string,
    readonly issues: z.ZodIssue[] | null,
    readonly rawContent: string,
  ) {
    super(message);
    this.name = 'StructuredOutputError';
  }
}

export interface OpenRouterTextReasonerOptions {
  client: OpenRouterClient;
  profiles?: ModelProfileRegistry;
  sink?: AiRequestSink;
  /** How many repair retries after a schema failure (default 1). */
  repairRetries?: number;
  /** Pseudonymous user id for provider abuse monitoring; never an e-mail. */
  userHash?: string | null;
  /** Attribution for `ai_requests` rows (learner id, DB profile id). Default: pseudonymous. */
  attribution?: AiAttributionSource | null;
}

/** Per-call options accepted by `OpenRouterTextReasoner` (a superset of the contract `TextReasonerOptions`). */
export interface OpenRouterTextReasonerCallOptions extends TextReasonerOptions {
  /** Overrides the adapter-level attribution for this call only. */
  attribution?: AiAttribution | null;
}

/** Convert a Zod schema to the JSON schema OpenRouter expects and decide whether `strict` can be enabled. */
export function toResponseFormat(name: string, schema: z.ZodType): JsonSchemaResponseFormat {
  const json = z.toJSONSchema(schema, { unrepresentable: 'any' }) as Record<string, unknown>;
  delete json.$schema;
  return { type: 'json_schema', json_schema: { name, strict: isStrictCompatible(json), schema: json } };
}

/** OpenAI-style strict mode requires every property to be required and no additionalProperties anywhere. */
export function isStrictCompatible(node: unknown): boolean {
  if (Array.isArray(node)) return node.every(isStrictCompatible);
  if (!node || typeof node !== 'object') return true;
  const obj = node as Record<string, unknown>;
  if (obj.type === 'object' && obj.properties && typeof obj.properties === 'object') {
    const keys = Object.keys(obj.properties as Record<string, unknown>);
    const required = Array.isArray(obj.required) ? (obj.required as string[]) : [];
    if (keys.length !== required.length || obj.additionalProperties !== false) return false;
  }
  return Object.values(obj).every(isStrictCompatible);
}

/** Extract the first JSON object/array from a reply that may contain code fences or prose. */
export function extractJson(content: string): string {
  const trimmed = content.trim();
  const fenced = /```(?:json)?\s*([\s\S]*?)```/i.exec(trimmed);
  const candidate = fenced?.[1]?.trim() ?? trimmed;
  const start = candidate.search(/[[{]/);
  if (start < 0) return candidate;
  const open = candidate[start];
  const close = open === '{' ? '}' : ']';
  const end = candidate.lastIndexOf(close);
  return end > start ? candidate.slice(start, end + 1) : candidate.slice(start);
}

export class OpenRouterTextReasoner implements TextReasoner {
  private readonly client: OpenRouterClient;
  private readonly profiles: ModelProfileRegistry;
  private readonly sink: AiRequestSink | null;
  private readonly repairRetries: number;
  private readonly userHash: string | null;
  private readonly attribution: AiAttributionSource | null;

  constructor(options: OpenRouterTextReasonerOptions) {
    this.client = options.client;
    this.profiles = options.profiles ?? new ModelProfileRegistry();
    this.sink = options.sink ?? null;
    this.repairRetries = options.repairRetries ?? 1;
    this.userHash = options.userHash ?? null;
    this.attribution = options.attribution ?? null;
  }

  async generateStructured<T>(task: AiTaskName, locale: LanguageContext, prompt: Prompt, schema: z.ZodType<T>, options: OpenRouterTextReasonerCallOptions = {}): Promise<T> {
    const profile = this.profiles.resolve({ task, targetVariety: locale.targetVariety, sourceLanguage: locale.sourceLanguage });
    // Only DB rows have ledger-valid profile ids; package defaults are deterministic hashes, not `ai_model_profiles.id`.
    const attribution = resolveAttribution(this.attribution, options.attribution);
    const ledgerProfileId = attribution.profileId ?? (profile.resolvedSource === 'db' ? profile.id : null);
    const models = options.onlyOverride && options.modelOverride
      ? [options.modelOverride]
      : ModelProfileRegistry.modelChain(profile, options.modelOverride);
    const traceId = options.traceId ?? newId();
    const responseFormat = toResponseFormat(`${task}_${prompt.templateId}`.replace(/[^a-zA-Z0-9_-]/g, '_').slice(0, 60), schema);
    const baseMessages: ChatMessage[] = [{ role: 'system', content: prompt.system }, ...(prompt.messages ?? []).map((m) => ({ role: m.role, content: m.content })), { role: 'user', content: prompt.user }];

    let messages = baseMessages;
    let lastError: StructuredOutputError | null = null;
    // Output budget for this attempt. A reply cut off by `max_tokens` (finish_reason "length") can never validate,
    // and re-asking under the same cap cannot succeed either: the repair attempt then runs with a larger budget.
    const verification = task === 'meaning_assessment' && prompt.templateId === 'semantic.meaning_match';
    const timeoutMs = options.timeoutMs ?? profile.params.timeoutMs;
    // One wall-clock budget across transport fallbacks and the optional repair.
    const deadline = verification ? AbortSignal.timeout(timeoutMs ?? 8_000) : undefined;
    let maxTokens = profile.params.maxOutputTokens ?? (verification ? 768 : undefined);
    // The profile's own setting, else what the caller asks for (a live conversation asks for none). The client sends
    // the value only to a model known to accept it.
    const reasoningEffort = profile.params.reasoningEffort ?? options.reasoningEffort;
    for (let attempt = 0; attempt <= this.repairRetries; attempt += 1) {
      if (attempt > 0 && deadline?.aborted) break;
      const startedAt = Date.now();
      let result;
      try {
        result = await this.client.chatCompletions(
          {
            models,
            messages,
            responseFormat,
            temperature: profile.params.temperature,
            shortCheck: verification,
            ...(reasoningEffort ? { reasoningEffort } : {}),
            maxTokens,
            topP: profile.params.topP,
            ...(this.userHash ? { user: this.userHash } : {}),
          },
          {
            timeoutMs,
            signal: deadline,
            maxRetries: profile.params.maxRetries ?? (verification ? 1 : undefined),
            tags: { task, traceId, templateId: prompt.templateId, templateVersion: prompt.templateVersion },
            ...(options.onPartialText ? { onContent: options.onPartialText } : {}),
          },
        );
      } catch (error) {
        const err = error as OpenRouterError;
        await this.emit({
          task,
          locale,
          attribution,
          profileId: ledgerProfileId,
          model: models[0] ?? profile.primaryModel,
          fallbackIndex: 0,
          latencyMs: Date.now() - startedAt,
          success: false,
          errorCode: err instanceof OpenRouterError ? err.kind : 'unknown',
          traceId,
          usage: null,
          cost: null,
          log: { attempt, templateId: prompt.templateId, templateVersion: prompt.templateVersion, profileSource: profile.resolvedSource, messages: redactMessages(messages) },
        });
        throw wrapOperatorError(error, 'Text generation', 'openrouter');
      }

      const parsed = safeParse(schema, result.content);
      const truncated = !parsed.success && result.finishReason === 'length';
      await this.emit({
        task,
        locale,
        attribution,
        profileId: ledgerProfileId,
        model: result.model,
        fallbackIndex: result.fallbackIndex,
        latencyMs: result.latencyMs,
        success: parsed.success,
        errorCode: parsed.success ? null : truncated ? 'output_truncated' : 'schema_validation_failed',
        traceId,
        usage: result.usage,
        cost: result.estimatedCostUsd,
        log: { attempt, templateId: prompt.templateId, templateVersion: prompt.templateVersion, requestId: result.requestId, generationId: result.generationId, provider: result.provider, finishReason: result.finishReason, maxTokens: maxTokens ?? null, messages: redactMessages(messages), strict: responseFormat.json_schema.strict ?? false, profileSource: profile.resolvedSource, reasoningEffort: result.reasoningEffort ?? null, ...(result.firstContentMs != null ? { firstContentMs: result.firstContentMs } : {}) },
      });
      if (parsed.success) return parsed.data;

      lastError = new StructuredOutputError(truncated ? `Model output for task ${task} was cut off by the output limit (${maxTokens ?? 'provider default'} tokens) before the JSON was complete` : `Model output failed schema validation for task ${task}`, parsed.issues, result.content);
      if (truncated && maxTokens !== undefined) maxTokens = Math.min(maxTokens * TRUNCATION_BUDGET_FACTOR, MAX_REPAIR_OUTPUT_TOKENS);
      // Repair instruction: show the raw output and the validation issues; ask for corrected JSON only.
      messages = [
        ...baseMessages,
        // A truncated fragment often contains no visible output at all (reasoning
        // exhausted the budget). Do not replay a partial or empty assistant turn.
        ...(truncated ? [] : [{ role: 'assistant' as const, content: result.content.slice(0, 6000) }]),
        {
          role: 'user',
          content: truncated
            ? `Your previous reply was cut off by the output limit before the JSON object was complete. Return ONLY a complete, compact JSON object that satisfies the schema: no reasoning, no commentary, no markdown, and keep every string short. Keep the same language, script and variety constraints as instructed.`
            : `Your previous reply did not match the required JSON schema. Problems:\n${formatIssues(parsed.issues)}\nReturn ONLY a corrected JSON object that satisfies the schema. Keep the same language, script and variety constraints as instructed.`,
        },
      ];
    }
    throw lastError ?? new StructuredOutputError('Structured generation failed', null, '');
  }

  private async emit(input: {
    task: AiTaskName;
    locale: LanguageContext;
    attribution: Required<AiAttribution>;
    profileId: string | null;
    model: string;
    fallbackIndex: number;
    latencyMs: number;
    success: boolean;
    errorCode: string | null;
    traceId: string;
    usage: { inputTokens: number | null; outputTokens: number | null } | null;
    cost: number | null;
    log: Record<string, unknown>;
  }): Promise<void> {
    if (!this.sink) return;
    await this.sink.record({
      occurredAt: nowIso(),
      userId: input.attribution.userId,
      enrollmentId: input.attribution.enrollmentId ?? input.locale.enrollmentId,
      task: input.task,
      provider: 'openrouter',
      model: input.model,
      profileId: input.profileId,
      fallbackIndex: input.fallbackIndex,
      latencyMs: input.latencyMs,
      inputTokens: input.usage?.inputTokens ?? null,
      outputTokens: input.usage?.outputTokens ?? null,
      audioSeconds: null,
      estimatedCostUsd: input.cost,
      success: input.success,
      errorCode: input.errorCode,
      traceId: input.traceId,
      redactedLog: { ...input.log, targetVariety: input.locale.targetVariety, sourceLanguage: input.locale.sourceLanguage, learnerLevel: input.locale.learnerLevel },
    });
  }
}

type SafeParseOutcome<T> = { success: true; data: T } | { success: false; issues: z.ZodIssue[] | null };

function safeParse<T>(schema: z.ZodType<T>, content: string): SafeParseOutcome<T> {
  let json: unknown;
  try {
    json = JSON.parse(extractJson(content));
  } catch (error) {
    return { success: false, issues: [{ code: 'custom', path: [], message: `Reply is not valid JSON: ${(error as Error).message}`, input: content } as z.ZodIssue] };
  }
  const parsed = schema.safeParse(json);
  if (parsed.success) return { success: true, data: parsed.data };
  return { success: false, issues: parsed.error.issues as z.ZodIssue[] };
}

const formatIssues = (issues: z.ZodIssue[] | null): string =>
  (issues ?? [])
    .slice(0, 12)
    .map((i) => `- ${i.path.map(String).join('.') || '(root)'}: ${i.message}`)
    .join('\n') || '- (no details)';
