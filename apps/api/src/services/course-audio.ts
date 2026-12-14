import type { TtsCache } from '@langquest/ai/speech/tts';
import { base64ToBytes, bytesToBase64 } from '@langquest/ai/util';
import { AudioOutputSchema, type AudioOutput } from '@langquest/contracts';
import { sha256Hex } from '@langquest/telemetry/privacy';
import type { CourseAudioBucket } from '../env';
import { problem } from '../http/envelope';
import type { Logger } from '../middleware/logging';
import type { EdgeCache } from './cache';
import phrases from './narration-phrases.json';

// Built by Flutter's narration_texts_test.dart from the actual lesson prompts.
// Each voice can share a sentence across courses that use the same language.
const narration: Record<string, readonly string[]> = phrases;
export function isCourseNarration(language: string, text: string): boolean {
  const allowed = narration[language];
  if (!Array.isArray(allowed)) return false;
  const hash = sha256Hex(text.trim()).slice(0, 32);
  let lo = 0,
    hi = allowed.length;
  while (lo < hi) {
    const i = (lo + hi) >>> 1;
    if (allowed[i]! < hash) lo = i + 1;
    else hi = i;
  }
  return allowed[lo] === hash;
}

const EDGE_SECONDS = 7 * 86_400;
const LEASE_MS = 70_000; // Exceeds the speech route deadline. A crashed Worker cannot block a clip forever.
const clipName = (key: string) => 'clips/' + key.replace(':', '/');
const pendingName = (key: string) => 'pending/' + key.replace(':', '/');
const onlyNew = () => new Headers({ 'If-None-Match': '*' });

/** Request-scoped adapter. Only the API's approved synthesis paths can enter it.
 * Keep playable bytes and playback metadata in R2. Never write learner or request identifiers. */
export function storedCourseAudio(
  bucket: CourseAudioBucket,
  log: Logger,
  edge: EdgeCache | undefined,
  waitUntil: (work: Promise<unknown>) => void,
): TtsCache {
  const leases = new Map<string, number>();
  const remember = (key: string, clip: AudioOutput, stored: boolean) => {
    if (!edge || !clip.base64 || clip.base64.length > 2 * 1024 * 1024) return;
    // An older edge-only clip (or a failed write) gets a chance to persist on its next read.
    const prefix = stored ? 'stored-audio:' : 'approved-audio:';
    waitUntil(edge.put(prefix + key, JSON.stringify(clip), EDGE_SECONDS).catch(() => undefined));
  };
  const fromEdge = async (key: string) => {
    try {
      const hit = await edge?.get(key);
      if (!hit) return null;
      const parsed = AudioOutputSchema.safeParse(JSON.parse(hit.body));
      return parsed.success && parsed.data.base64 && !parsed.data.url && !parsed.data.assetId
        ? { ...parsed.data, cached: true }
        : null;
    } catch {
      return null;
    }
  };
  const fromBucket = async (key: string) => {
    const obj = await bucket.get(clipName(key));
    if (!obj) return null;
    const bytes = new Uint8Array(await obj.arrayBuffer());
    const info = JSON.parse(obj.customMetadata?.playback ?? '{}');
    const clip = AudioOutputSchema.parse({
      ...info,
      assetId: null,
      url: null,
      base64: bytesToBase64(bytes),
      synthetic: true,
      cached: true,
    });
    if (!bytes.byteLength) throw new Error('Empty course audio object');
    remember(key, clip, true);
    return clip;
  };
  const save = async (key: string, clip: AudioOutput) => {
    if (!clip.synthetic || !clip.base64 || clip.url || clip.assetId) return;
    const { encoding, sampleRateHz, durationMs, provider, voiceId } = clip;
    const mime =
      encoding === 'mp3' ? 'audio/mpeg' : encoding === 'pcm16' ? 'audio/pcm' : 'audio/' + encoding;
    try {
      const bytes = base64ToBytes(clip.base64);
      if (!bytes.byteLength) return;
      const written = await bucket.put(clipName(key), bytes, {
        httpMetadata: { contentType: mime },
        customMetadata: {
          playback: JSON.stringify({ encoding, sampleRateHz, durationMs, provider, voiceId }),
        },
        onlyIf: onlyNew(),
      });
      if (written) {
        remember(key, clip, true);
        log.info('tts.course_audio_stored', { encoding, bytes: bytes.byteLength });
      } else {
        // A concurrent writer already established the permanent recording.
        await fromBucket(key);
      }
    } catch (error) {
      remember(key, clip, false);
      log.warn('tts.course_audio_write_failed', { error });
    }
  };
  const release = async (key: string) => {
    const until = leases.get(key);
    leases.delete(key);
    if (until && until > Date.now()) {
      await bucket
        .delete(pendingName(key))
        .catch((error) => log.warn('tts.course_audio_release_failed', { error }));
    }
  };
  return {
    async get(key) {
      const local = await fromEdge('stored-audio:' + key);
      if (local) return local;
      try {
        const existing = await fromBucket(key);
        if (existing) return existing;
        const old = await fromEdge('approved-audio:' + key);
        if (old) {
          await save(key, old);
          return old;
        }
        // R2 conditional creation coordinates the first listen across regions.
        // A waiter polls R2 for the result and never sends a duplicate model request.
        for (let attempt = 0; attempt < 12; attempt++) {
          let condition = onlyNew();
          if (attempt > 0) {
            await new Promise((resolve) => setTimeout(resolve, Math.min(2000, 200 * 2 ** attempt)));
            const ready = await fromBucket(key);
            if (ready) return ready;
            const pending = await bucket.get(pendingName(key));
            if (pending) {
              await pending.body.cancel();
              if (Date.now() - pending.uploaded.getTime() < LEASE_MS) continue;
              condition = new Headers({ 'If-Match': pending.httpEtag });
            }
          }
          const start = Date.now();
          const lock = await bucket.put(pendingName(key), crypto.randomUUID(), {
            onlyIf: condition,
          });
          if (!lock) continue;
          leases.set(key, start + LEASE_MS);
          // A previous first listener could have finished before we got the lock.
          const ready = await fromBucket(key);
          if (ready) await release(key);
          return ready;
        }
      } catch (error) {
        await release(key);
        log.warn('tts.course_audio_read_failed', { error });
        // A temporary storage failure should not silence the lesson. Save the
        // generated audio on the edge and promote it when R2 is healthy again.
        return fromEdge('approved-audio:' + key);
      }
      throw problem.provider('The lesson audio is still being prepared. Please try again.');
    },
    set: save,
    release,
  };
}
