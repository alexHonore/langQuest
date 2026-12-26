/**
 * Fetch-based OpenRouter client usable from Cloudflare Workers and Node (§8.2, CONVENTIONS §5).
 *
 * - `chatCompletions` sends `models: [primary, ...fallbacks]` (server-side provider fallback) AND performs
 *   client-side sequential fallback: OpenRouter rejects an unknown or endpoint-incompatible model id up
 *   front with HTTP 400 (verified live 2026-10-14), so the client drops that id and retries the rest.
 * - Bounded retries with exponential backoff on 408/429/5xx and timeouts (AbortController).
 * - `reasoningEffort` (thinking off for a call reply) goes only to models known to accept it: the request that
 *   carries it names those models alone and is tried once; when it fails, the usual request follows (`./reasoning`).
 * - `onContent` reads the answer while it is written (`stream: true`); the result is the same as without it.
 * - Usage → cost estimate via `PricingTable`; the provider-reported `usage.cost` wins when present.
 * - Learner text is redacted from every log line; every call carries a request id.
 * - `audio.transcriptions` (JSON base64 and multipart), `audio.speech` (bytes + mime), `models.list`.
 */
import type { ReasoningEffort } from '@langquest/contracts';
import { newId, sleepMs, bytesToBase64 } from '../util';
import { PricingTable, type ModelCatalogEntry } from './pricing';
import { modelsAccepting } from './reasoning';
import { redactChatRequest, redactErrorMessage } from './redact';

export const OPENROUTER_BASE_URL = 'https://openrouter.ai/api/v1';

export type OpenRouterErrorKind =
  | 'invalid_model'
  | 'rate_limited'
  | 'timeout'
  | 'server_error'
  | 'auth'
  | 'insufficient_credits'
  | 'bad_request'
  | 'payload_too_large'
  | 'network'
  | 'unknown';

export class OpenRouterError extends Error {
  readonly kind: OpenRouterErrorKind;
  readonly status: number | null;
  readonly requestId: string;
  readonly retryable: boolean;
  /** Model id OpenRouter named in an invalid-model rejection, when parseable. */
  readonly modelId: string | null;

  constructor(kind: OpenRouterErrorKind, message: string, opts: { status?: number | null; requestId: string; modelId?: string | null; cause?: unknown }) {
    super(redactErrorMessage(message), { cause: opts.cause });
    this.name = 'OpenRouterError';
    this.kind = kind;
    this.status = opts.status ?? null;
    this.requestId = opts.requestId;
    this.modelId = opts.modelId ?? null;
    this.retryable = kind === 'rate_limited' || kind === 'timeout' || kind === 'server_error' || kind === 'network';
  }
}

export interface AiLogger {
  debug?(event: string, fields: Record<string, unknown>): void;
  info(event: string, fields: Record<string, unknown>): void;
  warn(event: string, fields: Record<string, unknown>): void;
  error(event: string, fields: Record<string, unknown>): void;
}

export const silentLogger: AiLogger = { info() {}, warn() {}, error() {} };

export interface OpenRouterClientOptions {
  apiKey: string;
  baseUrl?: string;
  /** Injected for tests / custom runtimes. */
  fetch?: typeof fetch;
  /** Sent as `X-Title` / `HTTP-Referer` (OpenRouter app attribution; optional). */
  appName?: string;
  referer?: string;
  defaultTimeoutMs?: number;
  maxRetries?: number;
  logger?: AiLogger;
  pricing?: PricingTable;
  sleep?: (ms: number) => Promise<void>;
  requestIdFactory?: () => string;
  /** Base backoff in ms (doubles per retry, capped at 5 s, with jitter). */
  backoffBaseMs?: number;
  random?: () => number;
}

/** One part of a multimodal user message: text, or a recording (`input_audio`, base64; `wav` or `mp3`). */
export type ChatContentPart = { type: 'text'; text: string } | { type: 'input_audio'; input_audio: { data: string; format: 'wav' | 'mp3' } };

export interface ChatMessage {
  role: 'system' | 'user' | 'assistant';
  /** Plain text, or parts (text and audio) for models that listen. */
  content: string | readonly ChatContentPart[];
}

export interface JsonSchemaResponseFormat {
  type: 'json_schema';
  json_schema: { name: string; strict?: boolean; schema: Record<string, unknown> };
}

export interface ChatCompletionRequest {
  /** Ordered: primary first. Must all be real OpenRouter ids. */
  models: readonly string[];
  messages: readonly ChatMessage[];
  responseFormat?: JsonSchemaResponseFormat | { type: 'json_object' };
  temperature?: number;
  /** Bound hidden reasoning on short structured checks, only for supported models. */
  shortCheck?: boolean;
  /**
   * How much the model thinks before it answers (`none`: not at all, the answer starts at once). Sent only while the
   * model at the head of the list is known to accept the value, in a request that names only such models; any other
   * model, and the request that follows a refusal, keeps the model's own default. Ignored on a short check.
   */
  reasoningEffort?: ReasoningEffort;
  maxTokens?: number;
  topP?: number;
  stop?: readonly string[];
  seed?: number;
  /** OpenRouter provider routing preferences (e.g. `{ zdr: true }`). */
  provider?: Record<string, unknown>;
  /** Pseudonymous end-user id for provider abuse monitoring; never an e-mail. */
  user?: string;
}

export interface CallOptions {
  timeoutMs?: number;
  maxRetries?: number;
  signal?: AbortSignal;
  requestId?: string;
  /** Free-form tags for logs (task name, trace id). Never learner text. */
  tags?: Record<string, string>;
  /**
   * Chat completions only: read the answer while the model writes it. Called with all the text of the current
   * request so far, each time it grows; a retry or a fallback starts again from a shorter text. The result is the
   * same as without it (content, usage and cost come from the stream's last events).
   */
  onContent?: (soFar: string) => void;
}

export interface TokenUsage {
  inputTokens: number | null;
  outputTokens: number | null;
  cachedTokens: number | null;
  /** Cost as reported by OpenRouter (`usage.cost`), when present. */
  reportedCostUsd: number | null;
}

export interface ChatCompletionResult {
  requestId: string;
  generationId: string | null;
  model: string;
  provider: string | null;
  content: string;
  finishReason: string | null;
  usage: TokenUsage;
  /** Reported cost when available, otherwise estimated from the pricing table; `null` when unknown. */
  estimatedCostUsd: number | null;
  latencyMs: number;
  /** Index in the *original* `models` array of the model that answered. */
  fallbackIndex: number;
  attempts: number;
  /** The `reasoning.effort` the answering request carried; null or absent when it carried none. */
  reasoningEffort?: ReasoningEffort | null;
  /** With `onContent`: when the first text of the answering request arrived, in ms from the start of the call. */
  firstContentMs?: number | null;
}

export interface TranscriptionRequest {
  model: string;
  audio: { base64: string; format: string } | { bytes: Uint8Array; format: string; mimeType?: string };
  /** ISO-639-1 hint (OpenRouter normalises it across providers). */
  language?: string;
  temperature?: number;
  responseFormat?: 'json' | 'verbose_json';
  timestampGranularities?: ReadonlyArray<'segment' | 'word'>;
  /** `json` = base64 body (default for base64 input), `multipart` = OpenAI-style form upload (default for bytes). */
  transport?: 'json' | 'multipart';
  provider?: Record<string, unknown>;
}

export interface TranscriptionSegment {
  id: number;
  start: number;
  end: number;
  text: string;
  speaker: number | null;
  /** Whisper-style average log-probability when provided. */
  avgLogprob: number | null;
  noSpeechProb: number | null;
  /**
   * Whisper's `compression_ratio` (gzip ratio of the segment text): above 2.4 the decode is "too repetitive" by
   * Whisper's own rule (a hallucination loop). Passed through to the non-speech gate; null when not provided.
   */
  compressionRatio: number | null;
  /** Whisper's decoding `temperature` for the segment (above 0 = the decoder fell back after a failed decode). */
  temperature: number | null;
}

export interface TranscriptionWord {
  word: string;
  start: number;
  end: number;
  speaker: number | null;
  confidence: number | null;
}

export interface TranscriptionResponse {
  requestId: string;
  model: string;
  text: string;
  language: string | null;
  durationSeconds: number | null;
  confidence: number | null;
  segments: TranscriptionSegment[];
  words: TranscriptionWord[];
  usage: { seconds: number | null; inputTokens: number | null; outputTokens: number | null; reportedCostUsd: number | null };
  estimatedCostUsd: number | null;
  latencyMs: number;
}

export type SpeechResponseFormat = 'mp3' | 'pcm' | 'wav' | 'opus' | 'aac' | 'flac';

export interface SpeechRequest {
  model: string;
  input: string;
  voice?: string;
  responseFormat?: SpeechResponseFormat;
  /** Delivery instructions (Gemini TTS, OpenAI, Fish). Ignored elsewhere. */
  instructions?: string;
  /** Only sent when defined; many providers reject non-default values. */
  speed?: number;
  provider?: Record<string, unknown>;
}

export interface SpeechResponse {
  requestId: string;
  generationId: string | null;
  bytes: Uint8Array;
  mimeType: string;
  /** Parsed from `audio/pcm;rate=24000;channels=1` when present. */
  sampleRateHz: number | null;
  channels: number | null;
  characters: number;
  estimatedCostUsd: number | null;
  latencyMs: number;
}

export interface ModelInfo {
  id: string;
  name: string;
  inputModalities: string[];
  outputModalities: string[];
  supportedVoices: string[];
  supportedParameters: string[];
  contextLength: number | null;
  pricing: { prompt: number | null; completion: number | null };
}

interface RawErrorBody {
  error?: { message?: string; code?: number | string; metadata?: Record<string, unknown> };
  message?: string;
}

/** The fields of a chat completion body the client reads (the same whether it came whole or as a stream). */
interface ChatCompletionBody {
  id?: string;
  model?: string;
  provider?: string;
  choices?: Array<{ message?: { content?: string | null }; finish_reason?: string | null }>;
  usage?: { prompt_tokens?: number; completion_tokens?: number; cost?: number; prompt_tokens_details?: { cached_tokens?: number } };
  error?: { message?: string; code?: number | string };
}

const INVALID_MODEL_PATTERNS = [
  /^(\S+) is not a valid model ID/i,
  /^(\S+) is an? [\w-]+ model and cannot be used with/i,
  /model (\S+) (?:is )?not found/i,
  /No endpoints found for (\S+)/i,
];

/** Classify an OpenRouter error body + status. Exported for tests. */
export function classifyError(status: number, body: RawErrorBody | string | null, requestId: string): OpenRouterError {
  const message = typeof body === 'string' ? body : (body?.error?.message ?? body?.message ?? `HTTP ${status}`);
  for (const pattern of INVALID_MODEL_PATTERNS) {
    const match = pattern.exec(message);
    if (match) return new OpenRouterError('invalid_model', message, { status, requestId, modelId: match[1] ?? null });
  }
  if (status === 401 || status === 403) return new OpenRouterError('auth', message, { status, requestId });
  if (status === 402) return new OpenRouterError('insufficient_credits', message, { status, requestId });
  if (status === 408) return new OpenRouterError('timeout', message, { status, requestId });
  if (status === 413) return new OpenRouterError('payload_too_large', message, { status, requestId });
  if (status === 429) return new OpenRouterError('rate_limited', message, { status, requestId });
  if (status === 404 && /model/i.test(message)) return new OpenRouterError('invalid_model', message, { status, requestId });
  if (status >= 500) return new OpenRouterError('server_error', message, { status, requestId });
  if (status >= 400) return new OpenRouterError('bad_request', message, { status, requestId });
  return new OpenRouterError('unknown', message, { status, requestId });
}

const parsePcmContentType = (ct: string | null): { sampleRateHz: number | null; channels: number | null } => {
  if (!ct) return { sampleRateHz: null, channels: null };
  const rate = /rate=(\d+)/i.exec(ct);
  const ch = /channels=(\d+)/i.exec(ct);
  return { sampleRateHz: rate ? Number(rate[1]) : null, channels: ch ? Number(ch[1]) : null };
};

/** Most models OpenRouter accepts in one request's `models` fallback array (live 400 above this, 2026-11-11). */
export const OPENROUTER_MAX_MODELS = 3;

export class OpenRouterClient {
  readonly pricing: PricingTable;
  private readonly apiKey: string;
  private readonly baseUrl: string;
  private readonly fetchImpl: typeof fetch;
  private readonly logger: AiLogger;
  private readonly defaultTimeoutMs: number;
  private readonly maxRetries: number;
  private readonly sleep: (ms: number) => Promise<void>;
  private readonly requestIdFactory: () => string;
  private readonly backoffBaseMs: number;
  private readonly random: () => number;
  private readonly extraHeaders: Record<string, string>;

  constructor(options: OpenRouterClientOptions) {
    if (!options.apiKey) throw new Error('OpenRouterClient requires an apiKey');
    this.apiKey = options.apiKey;
    this.baseUrl = (options.baseUrl ?? OPENROUTER_BASE_URL).replace(/\/+$/, '');
    this.fetchImpl = options.fetch ?? globalThis.fetch.bind(globalThis);
    this.logger = options.logger ?? silentLogger;
    this.defaultTimeoutMs = options.defaultTimeoutMs ?? 30_000;
    this.maxRetries = options.maxRetries ?? 2;
    this.pricing = options.pricing ?? new PricingTable();
    this.sleep = options.sleep ?? sleepMs;
    this.requestIdFactory = options.requestIdFactory ?? newId;
    this.backoffBaseMs = options.backoffBaseMs ?? 400;
    this.random = options.random ?? Math.random;
    this.extraHeaders = {
      ...(options.referer ? { 'HTTP-Referer': options.referer } : {}),
      ...(options.appName ? { 'X-Title': options.appName } : {}),
    };
  }

  // ---------------------------------------------------------------------------
  // Chat completions
  // ---------------------------------------------------------------------------

  async chatCompletions(req: ChatCompletionRequest, options: CallOptions = {}): Promise<ChatCompletionResult> {
    if (req.models.length === 0) throw new Error('chatCompletions requires at least one model');
    const requestId = options.requestId ?? this.requestIdFactory();
    const maxRetries = options.maxRetries ?? this.maxRetries;
    const original = [...req.models];
    let candidates = [...original];
    let retries = 0;
    let attempts = 0;
    // Dropped for the rest of the call once a request that carried it was refused: the usual request follows.
    let effort = req.shortCheck ? undefined : req.reasoningEffort;
    const startedAt = Date.now();

    this.logger.info('openrouter.chat.request', { requestId, ...options.tags, ...redactChatRequest(req) });

    while (candidates.length > 0) {
      if (options.signal?.aborted) throw new OpenRouterError('timeout', 'Request deadline reached', { requestId });
      attempts += 1;
      // OpenRouter refuses a `models` array longer than three ("'models' array must have 3 items or fewer"): send the
      // first three; the rest stay queued and slide in when a head model is dropped below.
      // A request that carries a reasoning effort names only the head models that accept it: OpenRouter would hand
      // the same body to the next model of the list, and a model that must think refuses `none`.
      const accepting = effort ? modelsAccepting(candidates, effort) : 0;
      const sent = candidates.slice(0, Math.min(accepting || OPENROUTER_MAX_MODELS, OPENROUTER_MAX_MODELS));
      const sentEffort = accepting > 0 ? (effort ?? null) : null;
      const body: Record<string, unknown> = {
        messages: req.messages,
        ...(sent.length > 1 ? { models: sent } : { model: sent[0] }),
        ...(req.responseFormat ? { response_format: req.responseFormat } : {}),
        // Gemini 3.8 Flash counts thinking tokens against max_tokens. Low is its
        // smallest supported effort. Recheck after a client-side model fallback.
        ...(req.shortCheck && sent[0] === 'google/gemini-3.8-flash'
          ? { reasoning: { effort: 'low', exclude: true } } : {}),
        ...(sentEffort ? { reasoning: { effort: sentEffort } } : {}),
        ...(req.temperature !== undefined ? { temperature: req.temperature } : {}),
        ...(req.maxTokens !== undefined ? { max_tokens: req.maxTokens } : {}),
        ...(req.topP !== undefined ? { top_p: req.topP } : {}),
        ...(req.stop ? { stop: req.stop } : {}),
        ...(req.seed !== undefined ? { seed: req.seed } : {}),
        ...(req.provider ? { provider: req.provider } : {}),
        ...(req.user ? { user: req.user } : {}),
        ...(options.onContent ? { stream: true } : {}),
      };
      try {
        let firstContentMs: number | null = null;
        const { json, headers } = options.onContent
          ? await this.postStream('/chat/completions', body, requestId, options, (soFar) => {
              firstContentMs ??= Date.now() - startedAt;
              options.onContent?.(soFar);
            })
          : await this.postJson('/chat/completions', body, requestId, options);
        const data = json as ChatCompletionBody;
        if (data.error) throw classifyError(Number(data.error.code) || 500, { error: data.error }, requestId);
        const model = data.model ?? candidates[0] ?? original[0] ?? 'unknown';
        const content = data.choices?.[0]?.message?.content ?? '';
        const inputTokens = data.usage?.prompt_tokens ?? null;
        const outputTokens = data.usage?.completion_tokens ?? null;
        const reportedCostUsd = typeof data.usage?.cost === 'number' ? data.usage.cost : null;
        const estimated = reportedCostUsd ?? (inputTokens !== null && outputTokens !== null ? this.pricing.estimateChat(model, inputTokens, outputTokens) : null);
        const baseIndex = original.indexOf(model);
        const fallbackIndex = baseIndex >= 0 ? baseIndex : original.length - candidates.length;
        const result: ChatCompletionResult = {
          requestId,
          generationId: data.id ?? headers.get('x-generation-id'),
          model,
          provider: data.provider ?? null,
          content,
          finishReason: data.choices?.[0]?.finish_reason ?? null,
          usage: { inputTokens, outputTokens, cachedTokens: data.usage?.prompt_tokens_details?.cached_tokens ?? null, reportedCostUsd },
          estimatedCostUsd: estimated,
          latencyMs: Date.now() - startedAt,
          fallbackIndex,
          attempts,
          reasoningEffort: sentEffort,
          firstContentMs,
        };
        this.logger.info('openrouter.chat.response', { requestId, model, provider: result.provider, latencyMs: result.latencyMs, firstContentMs, reasoningEffort: sentEffort, inputTokens, outputTokens, estimatedCostUsd: estimated, fallbackIndex, attempts });
        return result;
      } catch (error) {
        const err = error instanceof OpenRouterError ? error : new OpenRouterError('network', (error as Error)?.message ?? 'network error', { requestId, cause: error });
        // A timed-out verification may have been processed already. Avoid a
        // second charge after its deadline, including via another provider.
        if (options.signal?.aborted || (req.shortCheck && err.kind === 'timeout')) throw err;
        if (err.kind === 'invalid_model') {
          const dropped = err.modelId && candidates.includes(err.modelId) ? err.modelId : candidates[0];
          candidates = candidates.filter((m) => m !== dropped);
          this.logger.warn('openrouter.chat.fallback', { requestId, dropped, remaining: candidates, reason: err.kind });
          if (candidates.length > 0) continue;
          throw err;
        }
        // The request that carried a reasoning effort is tried once. Whatever went wrong with it, the usual request
        // follows at once: the same models with their fallbacks, each thinking as it does by default, so OpenRouter
        // can answer from the next model itself. It stands for the retry of the failed attempt when that one could
        // be retried. Not after a refusal the usual request would meet as well (the key, the credit, the body size).
        if (sentEffort && !['auth', 'insufficient_credits', 'payload_too_large'].includes(err.kind)) {
          effort = undefined;
          if (err.retryable && retries < maxRetries) retries += 1;
          this.logger.warn('openrouter.chat.reasoning_dropped', { requestId, effort: sentEffort, kind: err.kind, status: err.status });
          continue;
        }
        if (err.retryable && retries < maxRetries) {
          retries += 1;
          const delay = this.backoffDelay(retries);
          this.logger.warn('openrouter.chat.retry', { requestId, retry: retries, delayMs: delay, kind: err.kind, status: err.status });
          await this.sleep(delay);
          continue;
        }
        // OpenRouter has already tried the supplied fallback list. Do not
        // restart a short check for each model on a provider-wide outage.
        if (!req.shortCheck && err.retryable && candidates.length > 1) {
          // Retries exhausted on this head model: advance to the next fallback once more.
          const dropped = candidates[0];
          candidates = candidates.slice(1);
          retries = 0;
          this.logger.warn('openrouter.chat.fallback', { requestId, dropped, remaining: candidates, reason: 'retries_exhausted' });
          continue;
        }
        this.logger.error('openrouter.chat.error', { requestId, kind: err.kind, status: err.status, message: err.message });
        throw err;
      }
    }
    throw new OpenRouterError('invalid_model', 'All configured models were rejected by OpenRouter', { requestId });
  }

  // ---------------------------------------------------------------------------
  // Audio
  // ---------------------------------------------------------------------------

  readonly audio = {
    transcriptions: (req: TranscriptionRequest, options: CallOptions = {}): Promise<TranscriptionResponse> => this.transcribe(req, options),
    speech: (req: SpeechRequest, options: CallOptions = {}): Promise<SpeechResponse> => this.speech(req, options),
  };

  private async transcribe(req: TranscriptionRequest, options: CallOptions): Promise<TranscriptionResponse> {
    const requestId = options.requestId ?? this.requestIdFactory();
    const transport = req.transport ?? ('bytes' in req.audio ? 'multipart' : 'json');
    const startedAt = Date.now();
    this.logger.info('openrouter.stt.request', { requestId, ...options.tags, model: req.model, transport, format: req.audio.format, language: req.language ?? null, bytes: 'bytes' in req.audio ? req.audio.bytes.byteLength : Math.floor((req.audio.base64.length * 3) / 4) });

    let json: unknown;
    if (transport === 'json') {
      const data = 'bytes' in req.audio ? bytesToBase64(req.audio.bytes) : req.audio.base64;
      const body: Record<string, unknown> = {
        model: req.model,
        input_audio: { data, format: req.audio.format },
        ...(req.language ? { language: req.language } : {}),
        ...(req.temperature !== undefined ? { temperature: req.temperature } : {}),
        ...(req.responseFormat ? { response_format: req.responseFormat } : {}),
        ...(req.timestampGranularities ? { timestamp_granularities: req.timestampGranularities } : {}),
        ...(req.provider ? { provider: req.provider } : {}),
      };
      json = (await this.withRetries(requestId, options, () => this.postJson('/audio/transcriptions', body, requestId, options))).json;
    } else {
      const form = new FormData();
      const bytes = 'bytes' in req.audio ? req.audio.bytes : base64ToBytesLocal(req.audio.base64);
      const mime = ('bytes' in req.audio && req.audio.mimeType) || mimeForFormat(req.audio.format);
      form.append('file', new Blob([bytes as BlobPart], { type: mime }), `audio.${req.audio.format}`);
      form.append('model', req.model);
      if (req.language) form.append('language', req.language);
      if (req.temperature !== undefined) form.append('temperature', String(req.temperature));
      if (req.responseFormat) form.append('response_format', req.responseFormat);
      for (const g of req.timestampGranularities ?? []) form.append('timestamp_granularities[]', g);
      json = (await this.withRetries(requestId, options, () => this.postForm('/audio/transcriptions', form, requestId, options))).json;
    }

    const data = json as {
      text?: string;
      language?: string;
      duration?: number;
      confidence?: number;
      segments?: Array<{ id?: number; start?: number; end?: number; text?: string; speaker?: number; avg_logprob?: number; no_speech_prob?: number; compression_ratio?: number; temperature?: number }>;
      words?: Array<{ word?: string; start?: number; end?: number; speaker?: number; confidence?: number }>;
      usage?: { seconds?: number; cost?: number; input_tokens?: number; output_tokens?: number; total_tokens?: number };
      error?: { message?: string; code?: number };
    };
    if (data.error) throw classifyError(Number(data.error.code) || 500, { error: data.error }, requestId);
    const seconds = data.usage?.seconds ?? data.duration ?? null;
    const inputTokens = data.usage?.input_tokens ?? null;
    const outputTokens = data.usage?.output_tokens ?? null;
    const reportedCostUsd = typeof data.usage?.cost === 'number' ? data.usage.cost : null;
    const result: TranscriptionResponse = {
      requestId,
      model: req.model,
      text: (data.text ?? '').trim(),
      language: data.language ?? null,
      durationSeconds: data.duration ?? seconds,
      confidence: typeof data.confidence === 'number' ? data.confidence : null,
      segments: (data.segments ?? []).map((s, i) => ({
        id: s.id ?? i,
        start: s.start ?? 0,
        end: s.end ?? 0,
        text: (s.text ?? '').trim(),
        speaker: typeof s.speaker === 'number' ? s.speaker : null,
        avgLogprob: typeof s.avg_logprob === 'number' ? s.avg_logprob : null,
        noSpeechProb: typeof s.no_speech_prob === 'number' ? s.no_speech_prob : null,
        compressionRatio: finiteOrNull(s.compression_ratio),
        temperature: finiteOrNull(s.temperature),
      })),
      words: (data.words ?? []).map((w) => ({
        word: (w.word ?? '').trim(),
        start: w.start ?? 0,
        end: w.end ?? 0,
        speaker: typeof w.speaker === 'number' ? w.speaker : null,
        confidence: typeof w.confidence === 'number' ? w.confidence : null,
      })),
      usage: { seconds, inputTokens, outputTokens, reportedCostUsd },
      estimatedCostUsd: reportedCostUsd ?? this.pricing.estimateTranscription(req.model, seconds, inputTokens, outputTokens),
      latencyMs: Date.now() - startedAt,
    };
    this.logger.info('openrouter.stt.response', { requestId, model: req.model, latencyMs: result.latencyMs, seconds, chars: result.text.length, language: result.language, estimatedCostUsd: result.estimatedCostUsd });
    return result;
  }

  private async speech(req: SpeechRequest, options: CallOptions): Promise<SpeechResponse> {
    const requestId = options.requestId ?? this.requestIdFactory();
    const startedAt = Date.now();
    this.logger.info('openrouter.tts.request', { requestId, ...options.tags, model: req.model, voice: req.voice ?? null, characters: req.input.length, responseFormat: req.responseFormat ?? null });
    const body: Record<string, unknown> = {
      model: req.model,
      input: req.input,
      ...(req.voice ? { voice: req.voice } : {}),
      ...(req.responseFormat ? { response_format: req.responseFormat } : {}),
      ...(req.instructions ? { instructions: req.instructions } : {}),
      ...(req.speed !== undefined ? { speed: req.speed } : {}),
      ...(req.provider ? { provider: req.provider } : {}),
    };
    // The sound is read inside the request, so the time limit, the caller's signal and the retries cover the whole
    // clip and not only its headers. A model that sends its sound while it is made (the lighter Gemini voice: first
    // sound after 0.4 to 0.5 s, the rest over the next half second or more) answers OK long before the clip is whole:
    // a stream that then stalls is a timeout, one that breaks is a network failure, neither is a clip.
    // `withResponse` reports whatever its reader throws as a network failure, so the reader returns what it found and
    // a refusal is raised here, classified.
    type Heard = { headers: Headers; bytes: Uint8Array } | { refused: { status: number; text: string } };
    const { headers, bytes } = await this.withRetries(requestId, options, async () => {
      const got = await this.withResponse<Heard>('POST', '/audio/speech', JSON.stringify(body), { 'Content-Type': 'application/json' }, requestId, options, async (res) =>
        res.ok ? { headers: res.headers, bytes: new Uint8Array(await res.arrayBuffer()) } : { refused: { status: res.status, text: await res.text() } });
      if ('refused' in got) {
        let parsed: RawErrorBody | string = got.refused.text;
        try {
          parsed = JSON.parse(got.refused.text) as RawErrorBody;
        } catch {
          /* keep text */
        }
        throw classifyError(got.refused.status, parsed, requestId);
      }
      return got;
    });
    const contentType = headers.get('content-type');
    const pcm = parsePcmContentType(contentType);
    const result: SpeechResponse = {
      requestId,
      generationId: headers.get('x-generation-id'),
      bytes,
      mimeType: (contentType ?? mimeForFormat(req.responseFormat ?? 'mp3')).split(';')[0]?.trim() ?? 'application/octet-stream',
      sampleRateHz: pcm.sampleRateHz,
      channels: pcm.channels,
      characters: req.input.length,
      estimatedCostUsd: this.pricing.estimateSpeech(req.model, req.input.length),
      latencyMs: Date.now() - startedAt,
    };
    this.logger.info('openrouter.tts.response', { requestId, model: req.model, latencyMs: result.latencyMs, bytes: bytes.byteLength, mimeType: result.mimeType, estimatedCostUsd: result.estimatedCostUsd });
    return result;
  }

  // ---------------------------------------------------------------------------
  // Models
  // ---------------------------------------------------------------------------

  readonly models = {
    /** List models, optionally filtered by output modality (`speech`, `transcription`, `text`). */
    list: async (filter: { outputModality?: 'speech' | 'transcription' | 'text' } = {}, options: CallOptions = {}): Promise<ModelInfo[]> => {
      const requestId = options.requestId ?? this.requestIdFactory();
      const qs = filter.outputModality ? `?output_modalities=${filter.outputModality}` : '';
      const res = await this.rawRequest('GET', `/models${qs}`, undefined, {}, requestId, options);
      if (!res.ok) throw classifyError(res.status, await res.text(), requestId);
      const data = (await res.json()) as { data?: ModelCatalogEntry[] };
      return (data.data ?? []).map((m) => ({
        id: m.id,
        name: m.name ?? m.id,
        inputModalities: m.architecture?.input_modalities ?? [],
        outputModalities: m.architecture?.output_modalities ?? [],
        supportedVoices: m.supported_voices ?? [],
        supportedParameters: m.supported_parameters ?? [],
        contextLength: m.context_length ?? null,
        pricing: { prompt: numOrNull(m.pricing?.prompt), completion: numOrNull(m.pricing?.completion) },
      }));
    },
    /**
     * Refresh the pricing table from the live catalog; returns the number of rows updated. The unfiltered
     * `/models` listing omits speech and transcription models (verified live 2026-10-14), so three catalogs are read.
     */
    refreshPricing: async (options: CallOptions = {}): Promise<number> => {
      let updated = 0;
      for (const qs of ['', '?output_modalities=speech', '?output_modalities=transcription']) {
        const requestId = options.requestId ?? this.requestIdFactory();
        const res = await this.rawRequest('GET', `/models${qs}`, undefined, {}, requestId, options);
        if (!res.ok) throw classifyError(res.status, await res.text(), requestId);
        const data = (await res.json()) as { data?: ModelCatalogEntry[] };
        updated += this.pricing.refreshFromCatalog(data.data ?? []);
      }
      return updated;
    },
    /** True when the id is listed in the live catalog (used to validate admin profile edits). */
    exists: async (modelId: string, options: CallOptions = {}): Promise<boolean> => {
      const all = await this.models.list({}, options);
      return all.some((m) => m.id === modelId);
    },
  };

  // ---------------------------------------------------------------------------
  // Transport
  // ---------------------------------------------------------------------------

  private backoffDelay(retry: number): number {
    const base = Math.min(5_000, this.backoffBaseMs * 2 ** (retry - 1));
    return Math.round(base + this.random() * base * 0.25);
  }

  private async withRetries<T>(requestId: string, options: CallOptions, run: () => Promise<T>): Promise<T> {
    const maxRetries = options.maxRetries ?? this.maxRetries;
    let retries = 0;
    for (;;) {
      try {
        return await run();
      } catch (error) {
        const err = error instanceof OpenRouterError ? error : new OpenRouterError('network', (error as Error)?.message ?? 'network error', { requestId, cause: error });
        if (err.retryable && retries < maxRetries) {
          retries += 1;
          const delay = this.backoffDelay(retries);
          this.logger.warn('openrouter.retry', { requestId, retry: retries, delayMs: delay, kind: err.kind });
          await this.sleep(delay);
          continue;
        }
        this.logger.error('openrouter.error', { requestId, kind: err.kind, status: err.status, message: err.message });
        throw err;
      }
    }
  }

  private async postJson(path: string, body: unknown, requestId: string, options: CallOptions): Promise<{ json: unknown; headers: Headers }> {
    // Providers may send headers well before the complete JSON body. Keep
    // both the request timeout and the verification deadline until it arrives.
    const { res, text } = await this.withResponse('POST', path, JSON.stringify(body), { 'Content-Type': 'application/json' }, requestId, options,
      async (res) => ({ res, text: await res.text() }));
    let json: unknown = null;
    try {
      json = text ? JSON.parse(text) : null;
    } catch {
      if (!res.ok) throw classifyError(res.status, text, requestId);
      throw new OpenRouterError('unknown', `Non-JSON response (${res.status})`, { status: res.status, requestId });
    }
    if (!res.ok) throw classifyError(res.status, json as RawErrorBody, requestId);
    return { json, headers: res.headers };
  }

  /**
   * A chat completion read while it is written (`stream: true`, server-sent events). `onContent` gets the whole text
   * so far each time it grows. Resolves with the same body a plain request returns, rebuilt from the events: the id,
   * the answering model and provider, the text, why it stopped, and the usage OpenRouter sends in its last event.
   * A refusal before the stream starts arrives as an HTTP error like any other; a provider failing midway sends an
   * event with `error`, classified the same way. A stream that ends without saying why it stopped was cut.
   * An upstream that answers with one JSON body all the same is read whole: `onContent` then gets the text once.
   */
  private async postStream(path: string, body: unknown, requestId: string, options: CallOptions, onContent: (soFar: string) => void): Promise<{ json: ChatCompletionBody; headers: Headers }> {
    // `withResponse` reports whatever its reader throws as a network failure, so the reader returns what it found
    // and the refusals are raised here, classified.
    const outcome = await this.withResponse('POST', path, JSON.stringify(body), { 'Content-Type': 'application/json', Accept: 'text/event-stream' }, requestId, options, async (res) => {
      if (!res.ok || !res.body) return { headers: res.headers, refused: { status: res.ok ? 502 : res.status, text: await res.text() } };
      if ((res.headers.get('content-type') ?? '').includes('application/json')) return { headers: res.headers, whole: await res.text() };
      const out: ChatCompletionBody = {};
      let content = '';
      let finishReason: string | null = null;
      let failure: OpenRouterError | null = null;
      const read = (line: string): void => {
        // Comment lines (": OPENROUTER PROCESSING") keep the connection open while the model starts.
        if (failure || !line.startsWith('data:')) return;
        const data = line.slice(5).trim();
        if (!data || data === '[DONE]') return;
        let event: ChatCompletionBody & { choices?: Array<{ delta?: { content?: string | null }; finish_reason?: string | null }> };
        try {
          event = JSON.parse(data) as typeof event;
        } catch {
          return; // a broken event is not the answer; the ending below says whether the stream completed
        }
        if (event.error) {
          failure = classifyError(Number(event.error.code) || 502, { error: event.error }, requestId);
          return;
        }
        out.id ??= event.id;
        out.model = event.model ?? out.model;
        out.provider = event.provider ?? out.provider;
        if (event.usage) out.usage = event.usage;
        const choice = event.choices?.[0];
        if (!choice) return;
        if (choice.finish_reason) finishReason = choice.finish_reason;
        const piece = choice.delta?.content;
        if (typeof piece === 'string' && piece) {
          content += piece;
          try {
            onContent(content);
          } catch (error) {
            // A listener that fails must not look like a failed answer (it would be asked, and paid, again).
            this.logger.warn('openrouter.chat.listener_failed', { requestId, message: redactErrorMessage((error as Error)?.message ?? 'listener failed') });
          }
        }
      };
      const reader = res.body.getReader();
      const decoder = new TextDecoder();
      let buffer = '';
      try {
        while (!failure) {
          const { done, value } = await reader.read();
          if (done) break;
          buffer += decoder.decode(value, { stream: true });
          let cut: number;
          while ((cut = buffer.indexOf('\n')) >= 0) {
            const line = buffer.slice(0, cut).trimEnd();
            buffer = buffer.slice(cut + 1);
            read(line);
          }
        }
        read((buffer + decoder.decode()).trimEnd());
      } finally {
        // An error event, or an abort: nothing more of this answer is read.
        await reader.cancel().catch(() => {});
      }
      out.choices = [{ message: { content }, finish_reason: finishReason }];
      return { headers: res.headers, json: out, failure: failure as OpenRouterError | null, finished: finishReason !== null };
    });
    if ('refused' in outcome && outcome.refused) {
      const { status, text } = outcome.refused;
      let parsed: RawErrorBody | string = text;
      try {
        parsed = text ? (JSON.parse(text) as RawErrorBody) : text;
      } catch {
        // not JSON: classified from the status and the raw text
      }
      throw classifyError(status, parsed, requestId);
    }
    if ('whole' in outcome && outcome.whole !== undefined) {
      let json: ChatCompletionBody;
      try {
        json = JSON.parse(outcome.whole) as ChatCompletionBody;
      } catch {
        throw new OpenRouterError('unknown', 'Non-JSON response from OpenRouter', { status: 200, requestId });
      }
      const content = json.choices?.[0]?.message?.content;
      if (!json.error && typeof content === 'string' && content) {
        try {
          onContent(content);
        } catch (error) {
          this.logger.warn('openrouter.chat.listener_failed', { requestId, message: redactErrorMessage((error as Error)?.message ?? 'listener failed') });
        }
      }
      return { json, headers: outcome.headers };
    }
    if (outcome.failure) throw outcome.failure;
    if (!outcome.finished) throw new OpenRouterError('network', 'The answer stream ended before the model finished', { requestId });
    return { json: outcome.json, headers: outcome.headers };
  }

  private async postForm(path: string, form: FormData, requestId: string, options: CallOptions): Promise<{ json: unknown; headers: Headers }> {
    const res = await this.rawPost(path, form, {}, requestId, options);
    const text = await res.text();
    let json: unknown = null;
    try {
      json = text ? JSON.parse(text) : null;
    } catch {
      throw classifyError(res.status, text, requestId);
    }
    if (!res.ok) throw classifyError(res.status, json as RawErrorBody, requestId);
    return { json, headers: res.headers };
  }

  private rawPost(path: string, body: BodyInit, headers: Record<string, string>, requestId: string, options: CallOptions): Promise<Response> {
    return this.rawRequest('POST', path, body, headers, requestId, options);
  }

  private async rawRequest(method: 'GET' | 'POST', path: string, body: BodyInit | undefined, headers: Record<string, string>, requestId: string, options: CallOptions): Promise<Response> {
    return this.withResponse(method, path, body, headers, requestId, options, async response => response);
  }

  private async withResponse<T>(method: 'GET' | 'POST', path: string, body: BodyInit | undefined, headers: Record<string, string>, requestId: string, options: CallOptions, read: (res: Response) => Promise<T>): Promise<T> {
    if (options.signal?.aborted) throw new OpenRouterError('timeout', 'Request deadline reached', { requestId });
    const controller = new AbortController();
    const timeoutMs = options.timeoutMs ?? this.defaultTimeoutMs;
    const timer = setTimeout(() => controller.abort(new Error(`timeout after ${timeoutMs}ms`)), timeoutMs);
    const onOuterAbort = () => controller.abort(options.signal?.reason);
    options.signal?.addEventListener('abort', onOuterAbort, { once: true });
    try {
      const response = await this.fetchImpl(`${this.baseUrl}${path}`, {
        method,
        headers: { Authorization: `Bearer ${this.apiKey}`, 'X-Request-Id': requestId, ...this.extraHeaders, ...headers },
        body,
        signal: controller.signal,
      });
      return await read(response);
    } catch (error) {
      if (controller.signal.aborted) {
        const reason = controller.signal.reason as Error | undefined;
        const isTimeout = reason?.name === 'TimeoutError' || /timeout/i.test(reason?.message ?? '');
        throw new OpenRouterError(isTimeout ? 'timeout' : 'network', reason?.message ?? 'aborted', { requestId, cause: error });
      }
      throw new OpenRouterError('network', (error as Error)?.message ?? 'fetch failed', { requestId, cause: error });
    } finally {
      clearTimeout(timer);
      options.signal?.removeEventListener('abort', onOuterAbort);
    }
  }
}

const numOrNull = (v: string | number | undefined | null): number | null => {
  if (v === undefined || v === null) return null;
  const n = Number(v);
  return Number.isFinite(n) ? n : null;
};

/** A provider number field, or null when absent / not a finite number. */
const finiteOrNull = (v: unknown): number | null => (typeof v === 'number' && Number.isFinite(v) ? v : null);

export const mimeForFormat = (format: string): string => {
  switch (format.toLowerCase()) {
    case 'mp3':
    case 'mpeg':
      return 'audio/mpeg';
    case 'wav':
      return 'audio/wav';
    case 'flac':
      return 'audio/flac';
    case 'ogg':
    case 'opus':
      return 'audio/ogg';
    case 'webm':
      return 'audio/webm';
    case 'm4a':
    case 'aac':
      return 'audio/mp4';
    case 'pcm':
    case 'pcm16':
      return 'audio/pcm';
    default:
      return 'application/octet-stream';
  }
};

function base64ToBytesLocal(base64: string): Uint8Array {
  const binary = atob(base64.replace(/\s+/g, ''));
  const out = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) out[i] = binary.charCodeAt(i);
  return out;
}
