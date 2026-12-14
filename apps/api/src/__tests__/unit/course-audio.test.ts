import { afterEach, describe, expect, it, vi } from 'vitest';
import { sha256Hex } from '@langquest/telemetry/privacy';
import type { CourseAudioBucket } from '../../env';
import { createLogger } from '../../middleware/logging';
import { createEdgeCache } from '../../services/cache';
import { isCourseNarration, storedCourseAudio } from '../../services/course-audio';
import { enrollmentRow, FakeBucket, profileRow, routeHarness } from './route-fixtures';

class CourseBucket implements CourseAudioBucket {
  storage = new FakeBucket();
  metadata = new Map<string, Record<string, string>>();
  failWrites = false;
  async get(key: string) {
    const obj = await this.storage.get(key);
    return obj && { ...obj, customMetadata: this.metadata.get(key) };
  }
  async put(
    key: string,
    content: Uint8Array | string,
    options: Parameters<CourseAudioBucket['put']>[2],
  ) {
    if (key.startsWith('clips/') && this.failWrites) throw Error('restart');
    if (options.onlyIf.get('If-None-Match') === '*' && this.storage.objects.has(key)) return null;
    const match = options.onlyIf.get('If-Match');
    if (match && match !== (await this.storage.head(key))?.httpEtag) return null;
    if (options.customMetadata) this.metadata.set(key, options.customMetadata);
    return this.storage.put(key, content, options);
  }
  async delete(key: string | string[]) {
    await this.storage.delete(key);
  }
}

const prompt = 'What do you answer?';
const speech = {
  base64: 'YWJj',
  synthetic: true,
  durationMs: 90,
  sampleRateHz: 24_000,
  assetId: null,
  url: null,
  encoding: 'mp3',
  provider: 'test',
  voiceId: 'test-voice',
  cached: false,
} as const;
const logger = createLogger('error', {}, () => {});
const setup = async (bucket: CourseBucket) => {
  const user = crypto.randomUUID();
  const h = routeHarness({ openRouter: true, env: { COURSE_AUDIO: bucket } });
  h.db.seed('profiles', [profileRow(user)]);
  const [enrollment] = h.db.seed('user_course_enrollments', [
    enrollmentRow(user, 'french', { source_language_code: 'en' }),
  ]);
  const token = await h.token(user);
  const narrate = (text = prompt, speed = 'normal') =>
    h.call('/v1/speech/narrate', { token, body: { enrollmentId: enrollment!.id, text, speed } });
  const speak = (input: Record<string, unknown>) =>
    h.call('/v1/speech/synthesize', {
      token,
      body: { enrollmentId: enrollment!.id, targetVarietyId: 'fr', ...input },
    });
  return { h, user, narrate, speak };
};
afterEach(() => {
  vi.unstubAllGlobals();
});

describe('permanent course speech', () => {
  it('recognises authored questions in the matching source language only', () => {
    expect(isCourseNarration('en', prompt)).toBe(true);
    expect(isCourseNarration('fr', 'Que répondez-vous ?')).toBe(true);
    expect(isCourseNarration('fr', prompt)).toBe(false);
    expect(isCourseNarration('en', prompt + ' Alex')).toBe(false);
    expect(isCourseNarration('en', 'How do you say “My private address”?')).toBe(false);
  });

  it('replays a real API response for a new learner on a cold Worker without a second synthesis', async () => {
    const bucket = new CourseBucket();
    const first = await setup(bucket);
    const generated = await first.narrate();
    expect(generated.status).toBe(200);
    expect(generated.json.data.audio.cached).toBe(false);
    expect(first.h.openrouter.callsTo('/audio/speech')).toHaveLength(1);
    const keys = [...bucket.storage.objects.keys()];
    expect(keys).toHaveLength(1);
    expect(keys[0]).toMatch(/^clips\/v2\/[0-9a-f]{64}$/);
    const meta = JSON.stringify([...bucket.metadata.values()]);
    expect(meta).not.toContain(first.user);
    expect(meta).not.toContain(prompt);
    expect(bucket.storage.objects.get(keys[0]!)!.bytes).toHaveLength(
      atob(generated.json.data.audio.base64).length,
    );
    first.h.restore();
    const second = await setup(bucket);
    const replay = await second.narrate();
    expect(replay.json.data.audio).toEqual({ ...generated.json.data.audio, cached: true });
    expect(second.h.openrouter.callsTo('/audio/speech')).toHaveLength(0);
    expect((await second.narrate(prompt, 'slow')).json.data.audio.cached).toBe(false);
    expect(bucket.storage.objects.size).toBe(2);
  });

  it('persists approved expression audio and excludes arbitrary input and private turns', async () => {
    const bucket = new CourseBucket();
    const f = await setup(bucket);
    const [lesson] = f.h.db.seed('expressions', [
      { canonical_text: 'Bonjour !', target_variety_id: 'fr', state: 'published', reviewed: true },
    ]);
    expect((await f.speak({ expressionId: lesson!.id })).status).toBe(200);
    expect((await f.speak({ text: 'Bonjour !' })).json.data.audio.cached).toBe(true);
    const text = 'Bonjour, exemple privé';
    f.h.db.seed('conversation_turns', [
      {
        speaker: 'character',
        text: null,
        text_hash: sha256Hex(text),
        session_id: crypto.randomUUID(),
        conversation_sessions: { user_id: f.user },
      },
    ]);
    expect((await f.speak({ text })).status).toBe(200);
    expect((await f.narrate('A private note.')).status).toBe(200);
    expect((await f.narrate('A private note.')).json.data.audio.cached).toBe(false);
    expect(bucket.storage.objects.size).toBe(1);
    expect(f.h.openrouter.callsTo('/audio/speech')).toHaveLength(4);
  });

  it('reserves a new clip across simultaneous requests and releases the reservation on failure', async () => {
    const bucket = new CourseBucket();
    const f = await setup(bucket);
    const responses = await Promise.all([f.narrate(), f.narrate()]);
    expect(responses.map((r) => r.status)).toEqual([200, 200]);
    expect(f.h.openrouter.callsTo('/audio/speech')).toHaveLength(1);
    f.h.openrouter.speech = () => ({ body: { error: { message: 'invalid' } }, status: 400 });
    expect((await f.narrate(prompt, 'slow')).status).not.toBe(200);
    expect([...bucket.storage.objects.keys()].every((k) => k.startsWith('clips/'))).toBe(true);
  });

  it('promotes old edge clips and retries failed storage on the next hit', async () => {
    const bucket = new CourseBucket();
    const edge = createEdgeCache({ cache: null });
    const make = () => storedCourseAudio(bucket, logger, edge, () => {});
    const key = 'v2:' + sha256Hex('sample');
    await edge.put('approved-audio:' + key, JSON.stringify(speech), 60);
    bucket.failWrites = true;
    expect((await make().get(key))?.base64).toBe(speech.base64);
    expect(bucket.storage.objects.size).toBe(0);
    bucket.failWrites = false;
    expect((await make().get(key))?.base64).toBe(speech.base64);
    expect(bucket.storage.objects.size).toBe(1);
    const cold = storedCourseAudio(bucket, logger, undefined, () => {});
    expect(await cold.get(key)).toEqual({ ...speech, cached: true });
  });

  it('can reclaim a reservation after a Worker stops', async () => {
    const bucket = new CourseBucket();
    const cache = storedCourseAudio(bucket, logger, undefined, () => {});
    const key = 'v2:' + sha256Hex('stopped');
    expect(await cache.get(key)).toBeNull();
    for (const item of bucket.storage.objects.values()) item.uploaded = new Date(0);
    const other = storedCourseAudio(bucket, logger, undefined, () => {});
    expect(await other.get(key)).toBeNull();
    await other.set(key, speech);
    await other.release!(key);
    expect(await other.get(key)).toEqual({ ...speech, cached: true });
  });
});
