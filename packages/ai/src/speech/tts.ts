/**
 * `SpeechSynthesizer` over OpenRouter `/audio/speech` with the per-variety voice registry, explicit
 * unsupported entries, and a cache-key helper for shared approved content (§12.1: cache TTS once per course,
 * never per learner; learner-personal text is never cached in the shared scope).
 */
import type { AudioOutput, Capability, SpeechSynthesizer } from '@langquest/contracts';
import { unsupportedCapability } from '@langquest/contracts';
import { capabilityForVariety } from '../capability/matrix';
import { capabilityFromStatus, resolveVariety, varietyBoundaryViolation } from '../capability/registry';
import { AiCapabilityError, AiProviderUnavailableError, wrapOperatorError } from '../errors';
import type { OpenRouterClient } from '../openrouter/client';
import { resolveAttribution, type AiAttribution, type AiAttributionSource, type AiRequestSink } from '../reasoner';
import { bytesToBase64, mp3DurationMs, newId, nowIso, pcm16DurationMs, sha256Hex } from '../util';
import { defaultVoiceFor, findVoice, liveModelFor, voicesForVariety, type VoiceEntry } from './voices';

export interface TtsCache {
  get(key: string): Promise<AudioOutput | null>;
  set(key: string, output: AudioOutput): Promise<void>;
  /** Release a first-generation reservation, even if synthesis failed. */
  release?(key: string): Promise<void>;
}

export interface SynthesizeOptions {
  /** `shared_approved` = approved static course content (cacheable across learners). Default `none`. */
  cacheScope?: 'shared_approved' | 'none';
  /**
   * A line a learner is waiting on (a call's reply): asked of the voice's lighter model first (`LIVE_VOICE_MODEL`),
   * with the voice's own model behind it as the safety net. Never applies to `shared_approved` content, which keeps
   * the voice's own model: its clips are stored, and heard beside the course's recordings.
   */
  live?: boolean;
  /**
   * Fires when nobody is waiting for this line any more (its turn was cancelled, the line was written again). The
   * request already sent is left to end; no further model is asked for the line.
   */
  signal?: AbortSignal;
  /** Relative speaking rate; 1 = normal. Models without speed control receive a slow-delivery instruction instead. */
  rate?: number;
  instructions?: string;
  traceId?: string;
  enrollmentId?: string | null;
  /** Overrides the adapter-level attribution for this call only. */
  attribution?: AiAttribution | null;
}

export interface OpenRouterSpeechSynthesizerOptions {
  client: OpenRouterClient;
  sink?: AiRequestSink;
  cache?: TtsCache;
  /** Attribution for `ai_requests` rows (learner id, DB profile id). Default: pseudonymous. */
  attribution?: AiAttributionSource | null;
  /**
   * Fires when the request these voices are made for is over (its time limit passed, its client left). Like
   * `SynthesizeOptions.signal`, for every line: no further model is asked.
   */
  signal?: AbortSignal;
}

export const TTS_CACHE_KEY_VERSION = 'v2';

/** Deterministic key for shared approved TTS: bind the text and all voice settings. */
export async function ttsCacheKey(input: { text: string; voiceId: string; rate?: number; model?: string; instructions?: string }): Promise<string> {
  const voice = findVoice(input.voiceId);
  const model = input.model ?? voice?.model ?? 'unknown';
  const rate = (input.rate ?? 1).toFixed(2);
  const text = input.text.normalize('NFC').replace(/\s+/g, ' ').trim();
  const settings = [model, input.voiceId, voice?.providerVoice, voice?.responseFormat, voice?.sampleRateHz, voice?.instructions, input.instructions, rate, text];
  return `${TTS_CACHE_KEY_VERSION}:${await sha256Hex(JSON.stringify(settings))}`;
}

/** Models with a documented `speed` parameter on OpenRouter (OpenAI only, per docs 2026-10-14). */
const SPEED_CAPABLE = new Set<string>(['openai/gpt-4o-mini-tts', 'openai/tts-1', 'openai/tts-1-hd']);

/**
 * Failures of the live model that the voice's own model may heal: the model or one of its settings is refused, its
 * provider fails or is busy, the connection broke. Not the account's own state (key, access, balance), which is the
 * same for every model, not a text that is too large, and not a request that ran out of the client's time: nobody is
 * still waiting for that voice. A request stopped from outside (the route's time limit, a learner who left) reaches
 * this list as a broken connection: `generate` asks the signals it was given before it asks another model.
 */
const ANOTHER_MODEL_MAY_ANSWER: ReadonlySet<string> = new Set(['invalid_model', 'bad_request', 'rate_limited', 'server_error', 'network', 'unknown']);

/** Under a tenth of a second, what the live model sent is not a clip (the game Worker's `finishPCM` has the same floor). */
const MIN_LIVE_CLIP_MS = 100;

// Preserve the provider's final samples, including a soft release, and pad
// only the missing quiet time. Duration and the cached payload must agree.
function finishMonoSpeech(bytes: Uint8Array, rate: number): Uint8Array {
  if (!bytes.byteLength || bytes.byteLength % 2) return bytes;
  const samples = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const tail = Math.round(rate * 0.24) * 2;
  for (let i = bytes.byteLength - 2; i >= Math.max(0, bytes.byteLength - tail); i -= 2) {
    if (Math.abs(samples.getInt16(i, true)) <= 40) continue;
    const finished = new Uint8Array(i + 2 + tail);
    finished.set(bytes);
    return finished;
  }
  return bytes;
}

export class OpenRouterSpeechSynthesizer implements SpeechSynthesizer {
  readonly provider = 'openrouter';
  private readonly client: OpenRouterClient;
  private readonly sink: AiRequestSink | null;
  private readonly cache: TtsCache | null;
  private readonly attribution: AiAttributionSource | null;
  private readonly signal: AbortSignal | null;

  constructor(options: OpenRouterSpeechSynthesizerOptions) {
    this.client = options.client;
    this.sink = options.sink ?? null;
    this.cache = options.cache ?? null;
    this.attribution = options.attribution ?? null;
    this.signal = options.signal ?? null;
  }

  /** Resolve the voice to use for a locale (+ optional voice id), enforcing the variety boundary. */
  resolveVoice(locale: string, voiceId?: string): { voice: VoiceEntry | null; capability: Capability } {
    const variety = resolveVariety(locale);
    if (!variety) return { voice: null, capability: unsupportedCapability(this.provider, ['locale_unsupported'], [`Unknown or ambiguous locale: ${locale}`]) };
    const entry = capabilityForVariety(variety).tts;
    const available = voicesForVariety(variety);
    if (!available.length) return { voice: null, capability: unsupportedCapability(this.provider, ['locale_unsupported'], [entry.evidence]) };
    let voice: VoiceEntry | null;
    if (voiceId) {
      voice = findVoice(voiceId);
      if (!voice) return { voice: null, capability: unsupportedCapability(this.provider, ['voice_unsupported'], [`Unknown voice ${voiceId}`]) };
      if (voice.varietyId !== variety) {
        return { voice: null, capability: unsupportedCapability(this.provider, ['variety_boundary', 'voice_unsupported'], [`Voice ${voiceId} belongs to ${voice.varietyId}, not ${variety}`]) };
      }
    } else {
      const regional = locale.toLowerCase() !== variety.toLowerCase() ? available.find((v) => v.locale.toLowerCase() === locale.toLowerCase())?.regionalOptionId ?? null : null;
      voice = defaultVoiceFor(variety, regional);
    }
    if (!voice) return { voice: null, capability: unsupportedCapability(this.provider, ['voice_unsupported']) };
    // Same rule as the capability registry: the voice's declared locale must denote the requested variety, so
    // direct `synthesize()` callers (realtime pipeline, API) can never be served a cross-variety voice silently.
    const boundary = varietyBoundaryViolation(this.provider, variety, voice.locale);
    if (boundary) return { voice: null, capability: { ...boundary, notes: [...boundary.notes, `voice=${voice.voiceId}`] } };
    // `model` speaks what is stored and is the one the evidence is about. A line a learner is waiting on is asked of
    // `live_model` first, where the voice has one: whoever reads this description must not take it for `model` alone.
    const liveModel = liveModelFor(voice);
    const capability = capabilityFromStatus({
      provider: this.provider,
      status: voice.status,
      effectiveLocale: voice.locale,
      latencyClass: voice.model.startsWith('google/') ? 'interactive' : 'realtime',
      features: { streaming: voice.responseFormat === 'pcm' },
      evidence: voice.evidence,
      notes: [`voice=${voice.voiceId}`, `model=${voice.model}`, ...(liveModel ? [`live_model=${liveModel}`] : []), 'synthetic=true'],
    });
    return { voice, capability };
  }

  async supports(locale: string, voiceId?: string): Promise<Capability> {
    return this.resolveVoice(locale, voiceId).capability;
  }

  async synthesize(text: string, locale: string, voiceId: string, options: SynthesizeOptions = {}): Promise<AudioOutput> {
    const { voice, capability } = this.resolveVoice(locale, voiceId || undefined);
    if (!voice || !capability.supported) throw new AiCapabilityError(`Speech synthesis is not available for ${locale} / ${voiceId}`, capability, locale);
    const rate = options.rate ?? 1;
    const key = options.cacheScope === 'shared_approved' && this.cache ? await ttsCacheKey({ text, voiceId: voice.voiceId, rate, model: voice.model, instructions: options.instructions }) : null;
    if (key && this.cache) {
      const hit = await this.cache.get(key);
      if (hit) return { ...hit, cached: true };
    }

    try {
      const output = await this.generate(text, voice, rate, options);
      if (key && this.cache) await this.cache.set(key, output);
      return output;
    } finally {
      if (key) await this.cache?.release?.(key);
    }
  }

  /**
   * The models asked for a line, in order. A live line that is not shared approved content is asked of the voice's
   * lighter model first; the voice's own model stays behind it. Every other line has the voice's own model only.
   */
  private modelsFor(voice: VoiceEntry, options: SynthesizeOptions): readonly string[] {
    const live = options.live && options.cacheScope !== 'shared_approved' ? liveModelFor(voice) : null;
    return live ? [live, voice.model] : [voice.model];
  }

  private async generate(text: string, voice: VoiceEntry, rate: number, options: SynthesizeOptions): Promise<AudioOutput> {
    const traceId = options.traceId ?? newId();
    const attribution = resolveAttribution(this.attribution, { ...(options.attribution ?? {}), ...(options.enrollmentId !== undefined ? { enrollmentId: options.enrollmentId } : {}) });
    const models = this.modelsFor(voice, options);
    // A second model is asked only while somebody is waiting for the line. A call that was hung up, a route out of
    // time or a draft that was written again must not cost a second request, nor a row for one that was never sent.
    const unwanted = (): boolean => !!(this.signal?.aborted || options.signal?.aborted);
    for (let index = 0; ; index += 1) {
      const model = models[index]!;
      const last = index === models.length - 1;
      const instructions = [voice.instructions, options.instructions, rate < 0.95 && !SPEED_CAPABLE.has(model) ? 'Speak slowly and clearly, with short pauses between phrases.' : null].filter(Boolean).join(' ') || undefined;
      const startedAt = Date.now();
      let res;
      try {
        res = await this.client.audio.speech(
          {
            model,
            input: text,
            voice: voice.providerVoice,
            responseFormat: voice.responseFormat,
            ...(instructions && (model.startsWith('google/') || model.startsWith('openai/') || model.startsWith('fish-audio/')) ? { instructions } : {}),
            ...(SPEED_CAPABLE.has(model) && rate !== 1 ? { speed: rate } : {}),
          },
          // The model in front of a safety net is asked once: the learner is waiting, and the net has the retries.
          { tags: { task: 'speech_synthesis', traceId }, ...(last ? {} : { maxRetries: 0 }) },
        );
      } catch (error) {
        const kind = (error as { kind?: string }).kind ?? 'unknown';
        // Every attempt is recorded under the model that was asked: a failed one may still have been billed.
        await this.record({ model, fallbackIndex: index, traceId, attribution, latencyMs: Date.now() - startedAt, success: false, errorCode: kind, cost: null, characters: text.length });
        if (!last && ANOTHER_MODEL_MAY_ANSWER.has(kind) && !unwanted()) continue;
        throw wrapOperatorError(error, 'Speech synthesis', this.provider);
      }
      const sampleRateHz = res.sampleRateHz ?? voice.sampleRateHz;
      // The model in front of a safety net must answer with sound. The lighter model sends its sound while it is made,
      // so a provider that gives up midway can close an OK answer with little or nothing in it, and an error page
      // can come back OK: neither is a clip, and the net speaks the line. The last model is taken as it always was.
      if (!last && voice.responseFormat === 'pcm' && (!res.mimeType.startsWith('audio/') || pcm16DurationMs(res.bytes.byteLength, sampleRateHz, res.channels ?? 1) < MIN_LIVE_CLIP_MS)) {
        await this.record({ model, fallbackIndex: index, traceId, attribution, latencyMs: res.latencyMs, success: false, errorCode: 'no_sound', cost: res.estimatedCostUsd, characters: text.length });
        if (!unwanted()) continue;
        throw new AiProviderUnavailableError('Speech synthesis is temporarily unavailable. Please try again in a moment.', this.provider);
      }
      const bytes = voice.encoding === 'pcm16' && (res.channels ?? 1) === 1 ? finishMonoSpeech(res.bytes, sampleRateHz) : res.bytes;
      const durationMs = voice.responseFormat === 'pcm' ? pcm16DurationMs(bytes.byteLength, sampleRateHz, res.channels ?? 1) : (mp3DurationMs(res.bytes) ?? estimateDurationMs(text));
      await this.record({ model, fallbackIndex: index, traceId, attribution, latencyMs: res.latencyMs, success: true, errorCode: null, cost: res.estimatedCostUsd, characters: text.length });
      const output: AudioOutput = {
        encoding: voice.encoding,
        sampleRateHz,
        durationMs,
        assetId: null,
        url: null,
        base64: bytesToBase64(bytes),
        provider: this.provider,
        voiceId: voice.voiceId,
        synthetic: true,
        cached: false,
      };
      return output;
    }
  }

  private async record(input: { model: string; fallbackIndex: number; traceId: string; attribution: Required<AiAttribution>; latencyMs: number; success: boolean; errorCode: string | null; cost: number | null; characters: number }): Promise<void> {
    if (!this.sink) return;
    await this.sink.record({
      occurredAt: nowIso(),
      userId: input.attribution.userId,
      enrollmentId: input.attribution.enrollmentId,
      task: 'speech_synthesis',
      provider: this.provider,
      model: input.model,
      profileId: input.attribution.profileId,
      fallbackIndex: input.fallbackIndex,
      latencyMs: input.latencyMs,
      inputTokens: input.characters,
      outputTokens: null,
      audioSeconds: null,
      estimatedCostUsd: input.cost,
      success: input.success,
      errorCode: input.errorCode,
      traceId: input.traceId,
      redactedLog: { characters: input.characters },
    });
  }
}

/** Rough fallback only used when a compressed stream cannot be parsed: ~14 characters per second of speech. */
export const estimateDurationMs = (text: string): number => Math.max(250, Math.round((text.length / 14) * 1000));
