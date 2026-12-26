/**
 * Per-request wiring of `@langquest/ai` (§8.2): model profiles come from `ai_model_profiles` (admin-editable,
 * no mobile rebuild — A25), requests are logged to `ai_requests`, learner audio assets resolve through R2 with
 * an ownership check, and approved TTS output is cached by content hash in R2.
 */
import { createAiServices, type AiServices } from '@langquest/ai';
import type { ModelProfile, AudioEncoding } from '@langquest/contracts';
import type { EdgeCache } from './cache';
import { verifiedAnswers } from './verified-answers';
import { AudioOutputSchema, taskForPurpose } from '@langquest/contracts';
import { rowToModelProfile } from '@langquest/db/development-models';
import type { DbClient } from '@langquest/db/client';
import { pseudonymizeLearnerId } from '@langquest/telemetry/privacy';
import { learnerPseudonymSalt } from '../lib/secrets';
import { combineAbortSignals } from '../middleware/security';
import type { AudioAssetResolver } from '@langquest/ai/speech/audio-input';
import type { TtsCache } from '@langquest/ai/speech/tts';
import type { ApiEnv, CourseAudioBucket } from '../env';
import { storedCourseAudio } from './course-audio';
import { problem } from '../http/envelope';
import type { Installation } from '../lib/installation';
import type { Logger } from '../middleware/logging';
import type { MediaStore } from './r2';
import { economise } from '../lib/ai-budget';
import { createAiRequestSink, createIncidentSink } from './telemetry';

const PROFILE_CACHE_TTL_MS = 60_000;
let profileCache: { loadedAt: number; profiles: ModelProfile[]; ids: Set<string> } | null = null;

export { rowToModelProfile } from '@langquest/db/development-models';

/** Load (cached per isolate) the DB profiles; failures fall back to the package defaults. */
export async function loadDbProfiles(service: DbClient, log: Logger, force = false): Promise<{ profiles: ModelProfile[]; ids: Set<string> }> {
  if (!force && profileCache && Date.now() - profileCache.loadedAt < PROFILE_CACHE_TTL_MS) return profileCache;
  const res = await service.from('ai_model_profiles').select('*');
  if (res.error) {
    log.error('ai.profiles_load_failed', { error: res.error.message });
    return profileCache ?? { profiles: [], ids: new Set() };
  }
  const profiles: ModelProfile[] = [];
  for (const row of res.data ?? []) {
    const p = rowToModelProfile(row);
    if (p) profiles.push(p);
    else log.warn('ai.profile_invalid', { id: row.id, task: row.task });
  }
  profileCache = { loadedAt: Date.now(), profiles, ids: new Set(profiles.map((p) => p.id)) };
  return profileCache;
}

/**
 * Rows handed to the registry overlay. Only ENABLED rows override the package defaults: the catalog seed ships
 * every `ai_model_profiles` row disabled until an admin runs smoke tests (§8.7), and a disabled row for the global
 * scope must not erase the default route for that task (that would turn every AI feature off).
 * Admin-reviewed overrides therefore win as soon as they are enabled; nothing else changes routing.
 */
export function overlayProfiles(profiles: readonly ModelProfile[]): ModelProfile[] {
  return profiles.filter((p) => p.enabled);
}

export const invalidateProfileCache = (): void => {
  profileCache = null;
};

export const encodingForMime = (mime: string): AudioEncoding => {
  const m = mime.toLowerCase();
  if (m.includes('mpeg') || m.includes('mp3')) return 'mp3';
  if (m.includes('mp4') || m.includes('m4a')) return 'm4a';
  if (m.includes('wav')) return 'wav';
  if (m.includes('flac')) return 'flac';
  if (m.includes('webm')) return 'webm_opus';
  if (m.includes('ogg') || m.includes('opus')) return 'opus';
  if (m.includes('aac')) return 'aac';
  return 'pcm16';
};

export interface AiWiringDeps {
  installation?: Installation;
  env: ApiEnv;
  service: DbClient;
  media: MediaStore;
  edge?: EdgeCache;
  courseAudio?: CourseAudioBucket;
  log: Logger;
  waitUntil: (p: Promise<unknown>) => void;
  userId: string | null;
  sessionId?: string | null;
  fetch?: typeof fetch;
  /**
   * Request-scoped abort signal (timeout / client disconnect). Every provider HTTP call made by these services is
   * bound to it, so work started by a handler stops once the response has already been sent as a timeout error.
   */
  signal?: AbortSignal;
  /** The learner is past the monthly soft limit: the economy route (`lib/ai-budget.ts`). */
  economy?: boolean;
}

/** Wrap `fetch` so every call is additionally aborted by `signal` (provider adapters keep their own timeouts). */
export function abortableFetch(base: typeof fetch, signal: AbortSignal | undefined): typeof fetch {
  if (!signal) return base;
  const wrapped: typeof fetch = (input, init) => {
    const initSignal = init?.signal ?? (input instanceof Request ? input.signal : undefined);
    return base(input, { ...init, signal: combineAbortSignals(signal, initSignal) });
  };
  return wrapped;
}

/** Resolve learner-owned (or published-lesson) audio assets for STT/pronunciation adapters. */
export function createAssetResolver(deps: Pick<AiWiringDeps, 'service' | 'media' | 'userId'>): AudioAssetResolver {
  return {
    async resolve(assetId) {
      const res = await deps.service.from('media_assets').select('id, storage_key, mime_type, owner_id, disposition, state, visibility, sample_rate_hz').eq('id', assetId).maybeSingle();
      if (res.error) throw problem.internal('Could not read the audio asset');
      const asset = res.data;
      if (!asset || asset.disposition !== 'active') throw problem.notFound('Audio asset');
      const owned = deps.userId !== null && asset.owner_id === deps.userId;
      if (!owned && asset.state !== 'published') throw problem.forbidden('You can only submit recordings you own');
      const encoding = encodingForMime(asset.mime_type);
      if (deps.media.canPresign) return { url: await deps.media.presignGet(asset.storage_key, 300), encoding, sampleRateHz: asset.sample_rate_hz };
      const head = await deps.media.head(asset.storage_key);
      if (!head) throw problem.notFound('Audio object');
      const bytes = await deps.media.readBytes(asset.storage_key, 0, head.size - 1);
      if (!bytes) throw problem.notFound('Audio object');
      return { bytes, encoding, sampleRateHz: asset.sample_rate_hz };
    },
  };
}

// Cache only approved synthetic clips. Storage-backed deployments retain their
// long-lived R2 copy. The edge cache also works when R2 is not provisioned.
export function createTtsCache(media: MediaStore, log: Logger, edge?: EdgeCache, waitUntil?: AiWiringDeps['waitUntil']): TtsCache {
  const remember = async (key: string, body: string) => {
    if (!edge || body.length > 2 * 1024 * 1024) return;
    const write = edge.put('approved-audio:' + key, body, 7 * 86_400).catch(() => undefined);
    if (waitUntil) waitUntil(write);
    else await write;
  };
  const decode = (body: string) => {
    const parsed = AudioOutputSchema.safeParse(JSON.parse(body));
    return parsed.success && parsed.data.base64 && !parsed.data.url ? { ...parsed.data, cached:true } : null;
  };
  const keyFor = (cacheKey: string): string => `tts/${cacheKey.replace(/[^a-z0-9:]/gi, '_')}.json`;
  return {
    async get(key) {
      if (edge) {
        try {
          const hit = await edge.get('approved-audio:' + key);
          const clip = hit && decode(hit.body);
          if (clip) return clip;
        } catch {
          // Entries are optional. Invalid or evicted data is always a miss.
        }
      }
      if (!media.available) return null;
      try {
        const head = await media.head(keyFor(key));
        if (!head) return null;
        const bytes = await media.readBytes(keyFor(key), 0, head.size - 1);
        if (!bytes) return null;
        const body = new TextDecoder().decode(bytes);
        const clip = decode(body);
        if (clip) await remember(key, body);
        return clip;
      } catch (error) {
        log.warn('tts.cache_read_failed', { error });
        return null;
      }
    },
    async set(key, output) {
      if (!output.synthetic || !output.base64 || output.url) return;
      const body = JSON.stringify(output);
      await remember(key, body);
      if (!media.available) return;
      try {
        await media.put(keyFor(key), new TextEncoder().encode(body), 'application/json');
      } catch (error) {
        log.warn('tts.cache_write_failed', { error });
      }
    },
  };
}

/** Build the AI services for this request. Throws `capability_unsupported` when OpenRouter is not configured. */
export async function buildAiServices(deps: AiWiringDeps): Promise<AiServices> {
  if (!deps.env.OPENROUTER_API_KEY) throw problem.unsupported('AI features are not configured on this deployment (OPENROUTER_API_KEY missing)');
  const loaded = await loadDbProfiles(deps.service, deps.log);
  const sink = createAiRequestSink({ installation: deps.installation, service: deps.service, log: deps.log, waitUntil: deps.waitUntil, knownProfileIds: () => loaded.ids, defaultUserId: deps.userId });
  // Learner pseudonyms are salted with a dedicated server secret (never the public anon key); without one the
  // ledger rows stay unhashed rather than computable by anyone holding a client bundle.
  const salt = learnerPseudonymSalt(deps.env);
  const fetchImpl = abortableFetch(deps.fetch ?? fetch, deps.signal);
  const services = await createAiServices(
    {
      OPENROUTER_API_KEY: deps.env.OPENROUTER_API_KEY,
      OPENROUTER_BASE_URL: deps.env.OPENROUTER_BASE_URL,
      AZURE_SPEECH_KEY: deps.env.AZURE_SPEECH_KEY,
      AZURE_SPEECH_REGION: deps.env.AZURE_SPEECH_REGION,
      AI_SESSION_TICKET_SECRET: deps.env.AI_SESSION_TICKET_SECRET,
      AI_REALTIME_CONNECT_URL: deps.env.AI_REALTIME_CONNECT_URL,
      AI_APP_NAME: 'LangQuest',
      AI_APP_REFERER: 'https://langquest.app',
    },
    {
      fetch: fetchImpl,
      // The same signal that stops the provider calls: once it has fired, a voice is not asked of a second model.
      signal: deps.signal,
      logger: { debug: (e, f) => deps.log.debug(e, f), info: (e, f) => deps.log.info(e, f), warn: (e, f) => deps.log.warn(e, f), error: (e, f) => deps.log.error(e, f) },
      requestSink: sink,
      incidentSink: createIncidentSink({ service: deps.service, log: deps.log, waitUntil: deps.waitUntil }, { userId: deps.userId, sessionId: deps.sessionId ?? null }),
      profileLoader: { load: async () => overlayProfiles(loaded.profiles).filter(p => taskForPurpose(p.task, 'learner')) },
      assetResolver: createAssetResolver(deps),
      ttsCache: deps.courseAudio
        ? storedCourseAudio(deps.courseAudio, deps.log, deps.edge, deps.waitUntil)
        : createTtsCache(deps.media, deps.log, deps.edge, deps.waitUntil),
      verifiedAnswers: (registry) => deps.edge && deps.userId && salt
        ? verifiedAnswers(deps.edge, registry, salt, deps.userId, deps.waitUntil)
        : undefined,
      userHash: deps.userId && salt ? pseudonymizeLearnerId(deps.userId, salt) : null,
    },
  );
  if (deps.economy) economise(services.profiles);
  return services;
}
