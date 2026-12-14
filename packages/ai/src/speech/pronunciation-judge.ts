/**
 * AI pronunciation feedback: an audio-capable model on OpenRouter listens to a learner's take of an approved phrase
 * and gives a score, word by word statuses and tips, in the learner's instruction language.
 *
 * Honesty (ADR-006 still holds for acoustic scores): this is a model *listening*, not an acoustic measurement. It is
 * returned as its own result (`method: 'ai_listening'`), never as a `PronunciationAssessment.numericScore`, and it is
 * never recorded as mastery evidence. The prompt makes the model transcribe what it hears in IPA before comparing it
 * with the expected IPA, because a model told the target phrase otherwise tends to "hear" the target (probe of
 * 2026-11-11: a silent-h error went unnoticed until the IPA-first step; afterwards a native take scored 100, an
 * English-accented take 62, the silent-h error 75 with the right tip, another language 0).
 */
import { z } from 'zod';
import type { SourceLanguageCode, VarietyId } from '@langquest/contracts';
import type { ChatCompletionResult, ChatContentPart, OpenRouterClient } from '../openrouter/client';
import type { ModelProfileRegistry } from '../profiles';
import type { AiAttribution, AiAttributionSource, AiRequestSink } from '../reasoner';
import { resolveAttribution, toResponseFormat } from '../reasoner';
import { bytesToBase64, newId, nowIso } from '../util';

/** Listening models, first choice first (Gemini Flash hears audio parts on OpenRouter). */
export const PRONUNCIATION_JUDGE_MODELS = ['google/gemini-3.8-flash', 'google/gemini-3.5-flash-lite'] as const;
export const PRONUNCIATION_JUDGE_VERSION = 'ai-listening@2026-11-11.1';

/** Formats the listening models accept as `input_audio`. */
export type JudgeAudioFormat = 'wav' | 'mp3';

const SOURCE_NAMES: Record<string, string> = { en: 'English', fr: 'French', es: 'Spanish', ru: 'Russian', ar: 'Arabic', pt: 'Portuguese', de: 'German', it: 'Italian' };

export interface PronunciationJudgeInput {
  audio: { bytes: Uint8Array; format: JudgeAudioFormat };
  /** The approved phrase the learner was asked to say, in its native script. */
  targetText: string;
  /** Its romanization, when the course shows one (helps the model with non-Latin scripts). */
  transliteration?: string | null;
  /** The variety in words, e.g. "Spanish (Spain, Castilian)", "Moroccan Arabic (Darija)". */
  varietyName: string;
  /** The learner's instruction language (ISO 639-1): tips are written in it. */
  sourceLanguage: string;
  /** The course's variety: the `pronunciation_feedback` model profile is resolved for it (an admin may override it). */
  targetVariety?: VarietyId;
}

export const JudgedWordSchema = z.object({
  word: z.string().min(1),
  status: z.enum(['good', 'unclear', 'mispronounced', 'missing']),
  tip: z.string().nullable().optional(),
});

/** What the model must answer (validated; anything else is a failed judgement). */
export const JudgementOutputSchema = z.object({
  targetIpa: z.string().default(''),
  heardIpa: z.string().default(''),
  heard: z.string().default(''),
  matchesTarget: z.boolean(),
  score: z.number(),
  words: z.array(JudgedWordSchema).max(40),
  summary: z.string().default(''),
  tip: z.string().default(''),
});

export type PronunciationBand = 'native_like' | 'clear_accent' | 'hard_to_understand' | 'off_target';

export interface PronunciationJudgement {
  score: number;
  band: PronunciationBand;
  matchesTarget: boolean;
  heard: string;
  heardIpa: string;
  targetIpa: string;
  words: { word: string; status: z.infer<typeof JudgedWordSchema>['status']; tip: string | null }[];
  summary: string;
  tip: string;
  model: string;
  version: string;
  latencyMs: number;
  costUsd: number | null;
}

/** The band a score falls in; a take that does not say the phrase is off target whatever its sound. */
export function bandFor(score: number, matchesTarget: boolean): PronunciationBand {
  if (!matchesTarget || score < 30) return 'off_target';
  if (score >= 90) return 'native_like';
  if (score >= 55) return 'clear_accent';
  return 'hard_to_understand';
}

/** The instructions given to the listening model. Pure, so tests can read it. */
export function judgePrompt(input: Omit<PronunciationJudgeInput, 'audio'>): string {
  const learner = SOURCE_NAMES[input.sourceLanguage] ?? input.sourceLanguage;
  const roman = input.transliteration ? ` (romanized: "${input.transliteration}")` : '';
  return [
    `You are a strict, encouraging pronunciation coach for learners whose first language is ${learner}, learning ${input.varietyName}.`,
    `The learner was asked to say: "${input.targetText}"${roman}.`,
    `Do NOT assume the learner said it correctly. First recall the pronunciation errors ${learner} speakers typically make in ${input.varietyName} (vowels, consonants, stress, tones or length where they matter), then listen for them.`,
    'Step 1 ("targetIpa"): the expected native pronunciation of the phrase in this variety, in IPA.',
    'Step 2 ("heardIpa"): exactly what you hear, sound by sound, in IPA, as if you did not know the target.',
    'Step 3: compare heardIpa with targetIpa word by word. A word with any wrong sound is "mispronounced"; a word you cannot make out is "unclear"; a word not said is "missing".',
    'Step 4 ("score", an integer 0-100): native-like 90-100; understandable with a clear foreign accent 55-80; hard to understand 30-55; wrong words, another language or no speech below 30 (and "matchesTarget": false).',
    `Write "summary" (one sentence), "tip" (the single most useful thing to practise) and every word "tip" in ${learner}, simply, for a beginner. List "words" in the order of the target phrase, spelled exactly as in it.`,
    'Answer with JSON only: {"targetIpa": string, "heardIpa": string, "heard": string (what you heard, in the target script), "matchesTarget": boolean, "score": integer, "words": [{"word": string, "status": "good"|"unclear"|"mispronounced"|"missing", "tip": string|null}], "summary": string, "tip": string}',
  ].join('\n');
}

/** Pull the JSON object out of a model answer (tolerates code fences or a sentence around it). */
export function parseJudgement(content: string): z.infer<typeof JudgementOutputSchema> | null {
  const start = content.indexOf('{');
  const end = content.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  try {
    const parsed = JudgementOutputSchema.safeParse(JSON.parse(content.slice(start, end + 1)));
    return parsed.success ? parsed.data : null;
  } catch {
    return null;
  }
}

// --- One report for a whole mission ----------------------------------------------------------------------------------

/**
 * The takes of one mission are listened to together, once, at its end: one model call instead of one per take (the
 * owner's cost rule of 2026-12-11). A mission has six to eight lines to say, plus a few variants.
 */
export const PRONUNCIATION_REPORT_MAX_TAKES = 12;
export const PRONUNCIATION_REPORT_VERSION = 'ai-listening-report@2026-12-11.1';

export interface PronunciationReportTake {
  audio: { bytes: Uint8Array; format: JudgeAudioFormat };
  /** The approved phrase this take should say, in its native script. */
  targetText: string;
  transliteration?: string | null;
}

export interface PronunciationReportInput {
  takes: readonly PronunciationReportTake[];
  varietyName: string;
  /** The learner's instruction language (ISO 639-1): every tip is written in it. */
  sourceLanguage: string;
  targetVariety?: VarietyId;
}

const ReportLineOutputSchema = z.object({
  line: z.number().int(),
  targetIpa: z.string().default(''),
  heardIpa: z.string().default(''),
  heard: z.string().default(''),
  matchesTarget: z.boolean(),
  score: z.number(),
  words: z.array(JudgedWordSchema).max(40).default([]),
  tip: z.string().nullable().default(''),
});

/** What the model must answer for a mission (validated; anything else is a failed report). */
export const ReportOutputSchema = z.object({
  lines: z.array(ReportLineOutputSchema).max(PRONUNCIATION_REPORT_MAX_TAKES * 2),
  summary: z.string().default(''),
  strengths: z.array(z.string()).default([]),
  focus: z.array(z.object({ title: z.string(), tip: z.string(), lines: z.array(z.number().int()).default([]) })).default([]),
});
export type ReportOutput = z.infer<typeof ReportOutputSchema>;

export interface PronunciationReportLine {
  score: number;
  band: PronunciationBand;
  matchesTarget: boolean;
  heard: string;
  heardIpa: string;
  targetIpa: string;
  words: PronunciationJudgement['words'];
  /** The most useful thing to practise on this phrase; empty when there is nothing to fix. */
  tip: string;
}

export interface PronunciationReportFocus {
  title: string;
  tip: string;
  /** Positions (0-based) of the takes where it was heard. */
  takes: number[];
}

export interface PronunciationReport {
  /** One per take, in the order the takes were given. */
  lines: PronunciationReportLine[];
  /** The mean of the lines' estimates. */
  score: number;
  band: PronunciationBand;
  summary: string;
  /** At most three things the learner did well. */
  strengths: string[];
  /** At most three things to rework, the most useful first. */
  focus: PronunciationReportFocus[];
  model: string;
  version: string;
  latencyMs: number;
  costUsd: number | null;
}

/** The instructions for a mission's report. Pure, so tests can read it. */
export function reportPrompt(input: Pick<PronunciationReportInput, 'varietyName' | 'sourceLanguage'> & { count: number }): string {
  const learner = SOURCE_NAMES[input.sourceLanguage] ?? input.sourceLanguage;
  return [
    `You are a strict, encouraging pronunciation coach for learners whose first language is ${learner}, learning ${input.varietyName}.`,
    `The learner has just finished a short conversation lesson. Below are ${input.count} recordings, numbered, each right after the phrase it should say.`,
    `Do NOT assume a phrase was said correctly. First recall the pronunciation errors ${learner} speakers typically make in ${input.varietyName} (vowels, consonants, stress, tones or length where they matter), then listen to every recording for them.`,
    'For each recording, in order ("line": its number):',
    '1. "targetIpa": the expected native pronunciation of its phrase in this variety, in IPA.',
    '2. "heardIpa": exactly what you hear, sound by sound, in IPA, as if you did not know the target.',
    '3. "words": every word of the phrase in order, spelled exactly as in it, with "status": "good", "mispronounced" (any wrong sound), "unclear" (you cannot make it out) or "missing" (not said); "tip" only for a word that is not good, else null.',
    '4. "score" (an integer 0-100): native-like 90-100; understandable with a clear foreign accent 55-80; hard to understand 30-55; wrong words, another language or no speech below 30 (and "matchesTarget": false).',
    '5. "heard": what you heard, in the phrase\'s script; "tip": the single most useful thing to practise on this phrase ("" when it is native-like).',
    'Then, for the whole lesson: "summary": one encouraging sentence on how the learner sounded; "strengths": up to 3 short, specific things they did well (a sound, a word, the rhythm; never generic praise); "focus": up to 3 things to rework, the most useful first, each with a short "title" (the sound or habit), a "tip" (how to fix it) and "lines" (the numbers of the recordings where it happened). A problem heard in several phrases is one focus item. "focus" is empty when everything is native-like.',
    `Write every summary, strength, title and tip in ${learner}, simply, for a beginner.`,
    'Answer with JSON only: {"lines": [{"line": integer, "targetIpa": string, "heardIpa": string, "heard": string, "matchesTarget": boolean, "score": integer, "words": [{"word": string, "status": "good"|"unclear"|"mispronounced"|"missing", "tip": string|null}], "tip": string}], "summary": string, "strengths": [string], "focus": [{"title": string, "tip": string, "lines": [integer]}]}',
  ].join('\n');
}

/** Pull a mission report out of a model answer; null unless it judges each of the [count] recordings exactly once. */
export function parseReport(content: string, count: number): ReportOutput | null {
  const start = content.indexOf('{');
  const end = content.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  try {
    const parsed = ReportOutputSchema.safeParse(JSON.parse(content.slice(start, end + 1)));
    if (!parsed.success) return null;
    const numbers = parsed.data.lines.map((l) => l.line).sort((a, b) => a - b);
    if (numbers.length !== count || numbers.some((n, i) => n !== i + 1)) return null;
    return parsed.data;
  } catch {
    return null;
  }
}

const clampScore = (score: number): number => Math.max(0, Math.min(100, Math.round(score)));
const cleanText = (text: string | null | undefined): string => (text ?? '').trim();

export class PronunciationJudgeError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'PronunciationJudgeError';
  }
}

export interface LlmPronunciationJudgeOptions {
  client: Pick<OpenRouterClient, 'chatCompletions'>;
  sink?: AiRequestSink | null;
  attribution?: AiAttributionSource | null;
  models?: readonly string[];
  /** Model profiles: the `pronunciation_feedback` profile (an admin's override, else the package default) picks the models. */
  profiles?: Pick<ModelProfileRegistry, 'find'> | null;
}

export class LlmPronunciationJudge {
  private readonly client: Pick<OpenRouterClient, 'chatCompletions'>;
  private readonly sink: AiRequestSink | null;
  private readonly attribution: AiAttributionSource | null;
  private readonly profiles: Pick<ModelProfileRegistry, 'find'> | null;
  readonly models: readonly string[];

  constructor(options: LlmPronunciationJudgeOptions) {
    this.client = options.client;
    this.sink = options.sink ?? null;
    this.attribution = options.attribution ?? null;
    this.models = options.models ?? PRONUNCIATION_JUDGE_MODELS;
    this.profiles = options.profiles ?? null;
  }

  /** The listening models for [input]: its profile's primary and fallbacks, else the built-in list. */
  modelsFor(input: Pick<PronunciationJudgeInput, 'targetVariety' | 'sourceLanguage'>): readonly string[] {
    if (!this.profiles || !input.targetVariety) return this.models;
    const profile = this.profiles.find({ task: 'pronunciation_feedback', targetVariety: input.targetVariety, sourceLanguage: input.sourceLanguage as SourceLanguageCode });
    return profile ? [profile.primaryModel, ...profile.fallbackModels] : this.models;
  }

  async judge(input: PronunciationJudgeInput, options: { traceId?: string; enrollmentId?: string | null; signal?: AbortSignal } = {}): Promise<PronunciationJudgement> {
    const traceId = options.traceId ?? newId();
    const attribution = resolveAttribution(this.attribution, options.enrollmentId !== undefined ? { enrollmentId: options.enrollmentId } : null);
    const started = Date.now();
    const models = this.modelsFor(input);
    let result: ChatCompletionResult;
    try {
      result = await this.client.chatCompletions(
        {
          models,
          temperature: 0,
          responseFormat: toResponseFormat('pronunciation_take', JudgementOutputSchema),
          shortCheck: true,
          maxTokens: 2048,
          messages: [
            {
              role: 'user',
              content: [
                { type: 'text', text: judgePrompt(input) },
                { type: 'input_audio', input_audio: { data: bytesToBase64(input.audio.bytes), format: input.audio.format } },
              ],
            },
          ],
        },
        { timeoutMs: 25_000, maxRetries: 1, signal: options.signal, requestId: traceId, tags: { task: 'pronunciation_feedback', traceId } },
      );
    } catch (error) {
      await this.record({ traceId, attribution, model: models[0] ?? 'unknown', latencyMs: Date.now() - started, success: false, errorCode: (error as { kind?: string }).kind ?? 'unknown', cost: null, usage: null });
      throw error;
    }
    const output = parseJudgement(result.content);
    await this.record({ traceId, attribution, model: result.model, latencyMs: result.latencyMs, success: output !== null, errorCode: output ? null : result.finishReason === 'length' ? 'output_truncated' : 'invalid_output', cost: result.estimatedCostUsd, usage: result.usage });
    if (!output) throw new PronunciationJudgeError('The listening model did not return a usable judgement');
    const score = Math.max(0, Math.min(100, Math.round(output.score)));
    return {
      score,
      band: bandFor(score, output.matchesTarget),
      matchesTarget: output.matchesTarget,
      heard: output.heard,
      heardIpa: output.heardIpa,
      targetIpa: output.targetIpa,
      words: output.words.map((w) => ({ word: w.word, status: w.status, tip: w.tip?.trim() ? w.tip.trim() : null })),
      summary: output.summary,
      tip: output.tip,
      model: result.model,
      version: PRONUNCIATION_JUDGE_VERSION,
      latencyMs: Date.now() - started,
      costUsd: result.estimatedCostUsd,
    };
  }

  /**
   * One report for the takes of a mission: every take is listened to in the same model call, then the lesson is
   * summed up (what went well, what to rework). Throws [PronunciationJudgeError] when the answer is unusable: a report
   * is never invented or completed by guesswork.
   */
  async report(input: PronunciationReportInput, options: { traceId?: string; enrollmentId?: string | null; signal?: AbortSignal } = {}): Promise<PronunciationReport> {
    const count = input.takes.length;
    if (count === 0 || count > PRONUNCIATION_REPORT_MAX_TAKES) throw new PronunciationJudgeError(`A report takes 1 to ${PRONUNCIATION_REPORT_MAX_TAKES} recordings, not ${count}`);
    const traceId = options.traceId ?? newId();
    const attribution = resolveAttribution(this.attribution, options.enrollmentId !== undefined ? { enrollmentId: options.enrollmentId } : null);
    const started = Date.now();
    const models = this.modelsFor(input);
    const parts: ChatContentPart[] = [{ type: 'text', text: reportPrompt({ varietyName: input.varietyName, sourceLanguage: input.sourceLanguage, count }) }];
    input.takes.forEach((take, i) => {
      const roman = take.transliteration ? ` (romanized: "${take.transliteration}")` : '';
      parts.push({ type: 'text', text: `Recording ${i + 1}: the phrase "${take.targetText}"${roman}.` });
      parts.push({ type: 'input_audio', input_audio: { data: bytesToBase64(take.audio.bytes), format: take.audio.format } });
    });
    let result: ChatCompletionResult;
    try {
      result = await this.client.chatCompletions(
        { models, temperature: 0, responseFormat: toResponseFormat('pronunciation_report', ReportOutputSchema),
          shortCheck: true, maxTokens: Math.min(6000, 1400 + 400 * count), messages: [{ role: 'user', content: parts }] },
        { timeoutMs: 45_000, maxRetries: 0, signal: options.signal, requestId: traceId, tags: { task: 'pronunciation_feedback', traceId } },
      );
    } catch (error) {
      await this.record({ traceId, attribution, model: models[0] ?? 'unknown', latencyMs: Date.now() - started, success: false, errorCode: (error as { kind?: string }).kind ?? 'unknown', cost: null, usage: null, mode: 'mission_report', takes: count });
      throw error;
    }
    const output = parseReport(result.content, count);
    await this.record({ traceId, attribution, model: result.model, latencyMs: result.latencyMs, success: output !== null, errorCode: output ? null : result.finishReason === 'length' ? 'output_truncated' : 'invalid_output', cost: result.estimatedCostUsd, usage: result.usage, mode: 'mission_report', takes: count });
    if (!output) throw new PronunciationJudgeError('The listening model did not return a usable report');
    const byNumber = new Map(output.lines.map((l) => [l.line, l]));
    const lines = input.takes.map((_, i): PronunciationReportLine => {
      const l = byNumber.get(i + 1)!;
      const score = clampScore(l.score);
      return {
        score,
        band: bandFor(score, l.matchesTarget),
        matchesTarget: l.matchesTarget,
        heard: cleanText(l.heard),
        heardIpa: cleanText(l.heardIpa),
        targetIpa: cleanText(l.targetIpa),
        words: l.words.map((w) => ({ word: w.word, status: w.status, tip: cleanText(w.tip) || null })),
        tip: cleanText(l.tip),
      };
    });
    const score = Math.round(lines.reduce((sum, l) => sum + l.score, 0) / lines.length);
    const takesOf = (numbers: readonly number[]) => [...new Set(numbers.filter((n) => n >= 1 && n <= count).map((n) => n - 1))].sort((a, b) => a - b);
    return {
      lines,
      score,
      band: bandFor(score, lines.some((l) => l.matchesTarget)),
      summary: cleanText(output.summary),
      strengths: output.strengths.map(cleanText).filter(Boolean).slice(0, 3),
      focus: output.focus
        .map((f) => ({ title: cleanText(f.title), tip: cleanText(f.tip), takes: takesOf(f.lines) }))
        .filter((f) => f.title && f.tip)
        .slice(0, 3),
      model: result.model,
      version: PRONUNCIATION_REPORT_VERSION,
      latencyMs: Date.now() - started,
      costUsd: result.estimatedCostUsd,
    };
  }

  private async record(input: {
    traceId: string;
    attribution: Required<AiAttribution>;
    model: string;
    latencyMs: number;
    success: boolean;
    errorCode: string | null;
    cost: number | null;
    usage: { inputTokens: number | null; outputTokens: number | null } | null;
    /** A mission's report (many takes in one call) rather than one take. */
    mode?: 'mission_report';
    takes?: number;
  }): Promise<void> {
    if (!this.sink) return;
    await this.sink.record({
      occurredAt: nowIso(),
      userId: input.attribution.userId,
      enrollmentId: input.attribution.enrollmentId,
      task: 'pronunciation_feedback',
      provider: 'openrouter',
      model: input.model,
      profileId: null,
      fallbackIndex: 0,
      latencyMs: input.latencyMs,
      inputTokens: input.usage?.inputTokens ?? null,
      outputTokens: input.usage?.outputTokens ?? null,
      audioSeconds: null,
      estimatedCostUsd: input.cost,
      success: input.success,
      errorCode: input.errorCode,
      traceId: input.traceId,
      redactedLog: input.mode === 'mission_report' ? { method: 'ai_listening', mode: 'mission_report', takes: input.takes ?? null, version: PRONUNCIATION_REPORT_VERSION } : { method: 'ai_listening', version: PRONUNCIATION_JUDGE_VERSION },
    });
  }
}
