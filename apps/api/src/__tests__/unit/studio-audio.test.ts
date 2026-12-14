import { beforeEach, afterEach, describe, expect, it } from 'vitest';
import { ttsCacheKey } from '@langquest/ai/speech/tts';
import { defaultVoiceFor } from '@langquest/ai/speech/voices';
import {
  CREATION_TTS_DEFAULT,
  type StudioAudioJob,
  type StudioAudioSelection,
} from '@langquest/contracts';
import { FakeBucket, routeHarness, type RouteHarness } from './route-fixtures';
import type { CourseAudioBucket } from '../../env';
import { library, unpack, contentKey, courseKey } from '../../services/studio-audio-plan';

function testStorage() {
  const store = new FakeBucket();
  const bucket: CourseAudioBucket = {
    get: (key) => store.get(key),
    head: (key) => store.head(key),
    delete: (key) => store.delete(key),
    list: (options) => store.list(options),
    async put(key, value, opts) {
      if (opts.onlyIf.get('If-None-Match') === '*' && store.objects.has(key)) return null;
      const tag = opts.onlyIf.get('If-Match');
      if (tag && tag !== (await store.head(key))?.httpEtag) return null;
      return store.put(key, value, opts);
    },
  };
  return { bucket, store };
}
const path = '/v1/admin/lesson-audio';
const course = 'japanese';
const track = library.tracks.find((t) => t.id === course)!;
const selection: StudioAudioSelection = {
  courses: [course],
  lessons: [track.lessons[0]!.id],
  parts: ['questions'],
  sources: ['en'],
  limit: 1,
  mode: 'missing',
};
const playable = () => ({
  bytes: new Uint8Array(48000).fill(4),
  contentType: 'audio/pcm;rate=24000;channels=1',
});
const owner = crypto.randomUUID(),
  admin = crypto.randomUUID();

describe('Studio lesson audio, offline provider and storage', () => {
  let h: RouteHarness, token: string, staff: string, store: FakeBucket;
  let files: Map<string, ArrayBuffer | string>, index: Record<string, string>;
  const json = (name: string) =>
    JSON.parse(
      new TextDecoder().decode(
        typeof files.get(name) === 'string'
          ? new TextEncoder().encode(String(files.get(name)))
          : (files.get(name) as ArrayBuffer),
      ),
    );
  const post = (route: string, body: unknown, actor = token) =>
    h.call(path + '/' + route, { method: 'POST', token: actor, body });
  const start = async (value: StudioAudioSelection = selection) => {
    const preview = await post('estimate', value);
    expect(preview.status, JSON.stringify(preview.json.error)).toBe(200);
    const result = await post('start', {
      selection: value,
      digest: preview.json.data.digest,
      confirmed: true,
    });
    expect(result.status, JSON.stringify(result.json.error)).toBe(200);
    return result.json.data.job as StudioAudioJob;
  };
  const advance = async (job: StudioAudioJob, action = 'generate') => {
    const result = await post('action', { id: job.id, revision: job.revision, action });
    expect(result.status, JSON.stringify(result.json.error)).toBe(200);
    return result.json.data.job as StudioAudioJob;
  };
  beforeEach(async () => {
    const f = testStorage();
    store = f.store;
    files = new Map();
    const block = await unpack(course);
    index = {
      [courseKey(course)]: 'content/chapters/japanese.' + block.chapters + '.json',
      [contentKey(course)]: 'content/voices/japanese.' + block.voices + '.json',
    };
    files.set('index.json', JSON.stringify({ schemaVersion: 1, files: index }));
    files.set(
      index[contentKey(course)]!,
      JSON.stringify({
        schemaVersion: 1,
        courseTrackId: course,
        voices: {},
        lines: { existing: { file: 'old.mp3' } },
        narration: ['fr'],
      }),
    );
    h = routeHarness({
      roles: { [owner]: ['super_admin'], [admin]: ['admin'] },
      openRouter: true,
      env: { COURSE_AUDIO: f.bucket },
      storage: async (request) => {
        const key = new URL(request.url).pathname.split('/langquest-content/')[1]!;
        if (request.method === 'GET')
          return files.has(key)
            ? new Response(files.get(key))
            : Response.json({ message: 'not found' }, { status: 404 });
        files.set(key, await request.arrayBuffer());
        return Response.json({ Key: key });
      },
    });
    h.openrouter.speech = playable;
    token = await h.token(owner);
    staff = await h.token(admin);
  });
  afterEach(async () => {
    await h.flush();
    h.restore();
    expect(h.blocked).toEqual([]);
  });

  it('limits writes to super admins and only accepts authored selections and explicit approval', async () => {
    expect((await h.call(path)).status).toBe(401);
    expect((await h.call(path, { token: await h.token(crypto.randomUUID()) })).status).toBe(403);
    expect((await h.call(path, { token: staff })).json.data.canGenerate).toBe(false);
    const quote = await post('estimate', selection, staff);
    expect(quote.json.data).toMatchObject({
      clips: 1,
      lessons: 1,
      model: CREATION_TTS_DEFAULT,
      counts: { questions: 1 },
    });
    expect(quote.json.data.estimateUsd).toBeGreaterThan(0);
    const body = { selection, digest: quote.json.data.digest, confirmed: true };
    expect((await post('start', body, staff)).status).toBe(403);
    expect(
      (await post('action', { id: crypto.randomUUID(), revision: 0, action: 'publish' }, staff))
        .status,
    ).toBe(403);
    expect(
      (await post('estimate', { ...selection, text: 'Read this instead' })).status,
    ).toBeGreaterThanOrEqual(400);
    expect(
      (await post('estimate', { ...selection, lessons: ['unlisted'] })).status,
    ).toBeGreaterThanOrEqual(400);
    expect((await post('start', { ...body, confirmed: false })).status).toBeGreaterThanOrEqual(400);
    expect(
      (await post('start', { ...body, selection: { ...selection, mode: 'regenerate' } })).status,
    ).toBe(409);
    expect(h.openrouter.calls).toHaveLength(0);
    expect(store.objects.size).toBe(0);
  });
  it('deduplicates repeated prompts and skips both existing dialogue and progressive R2 recordings', async () => {
    const result = await post('estimate', { ...selection, parts: ['dialogue'], limit: null });
    expect(result.json.data.clips).toBe(0);
    const value = { ...selection, lessons: [], limit: null };
    const before = (await post('estimate', value)).json.data;
    expect(before.duplicates).toBeGreaterThan(0);
    const key = await ttsCacheKey({
      text: before.examples[0],
      voiceId: defaultVoiceFor('en')!.voiceId,
    });
    store.putText('clips/' + key.replace(':', '/'), 'stored');
    const after = (await post('estimate', value)).json.data;
    expect(after.clips).toBe(before.clips - 1);
    expect(after.existing).toBe(1);
    expect(
      (await post('start', { selection: value, digest: before.digest, confirmed: true })).status,
    ).toBe(409);
    const job = await start();
    const next = await ttsCacheKey({
      text: job.estimate.examples[0]!,
      voiceId: defaultVoiceFor('en')!.voiceId,
    });
    store.putText('clips/' + next.replace(':', '/'), 'saved during run');
    expect(await advance(job)).toMatchObject({ skipped: 1, spentUsd: 0, phase: 'review' });
    expect(h.openrouter.calls).toHaveLength(0);
  });
  it('stages paid audio once, resumes safely, and publishes new maps only on approval', async () => {
    const job = await start({ ...selection, limit: 2 });
    expect(h.openrouter.calls).toHaveLength(0);
    const copy = files.get('index.json');
    const first = await advance(job);
    expect(first).toMatchObject({ phase: 'generating', done: 1, failed: 0 });
    expect((await post('action', { id: job.id, revision: 0, action: 'generate' })).status).toBe(
      409,
    );
    expect((await h.call(path, { token })).json.data.job).toEqual(first);
    expect(h.openrouter.callsTo('/audio/speech')).toHaveLength(1);
    expect(h.openrouter.calls[0]!.body).toMatchObject({
      model: CREATION_TTS_DEFAULT,
      voice: 'Sulafat',
      input: job.estimate.examples[0],
    });
    const review = await advance(first);
    expect(review.phase).toBe('review');
    expect(files.get('index.json')).toEqual(copy);
    expect(review.spentUsd).toBeGreaterThan(0);
    expect(review.samples).toHaveLength(2);
    expect(h.db.rows('ai_requests')).toHaveLength(2);
    const row = h.db.rows('ai_requests')[0]!;
    expect(row).toMatchObject({
      user_id: null,
      enrollment_id: null,
      success: true,
      redacted_log: { purpose: 'development' },
    });
    expect(row.redacted_log).not.toHaveProperty('installation');
    expect(await advance(review, 'publish')).toMatchObject({ phase: 'published' });
    const published = json('index.json').files;
    const voices = json(published[contentKey(course)]);
    expect(voices.narration).toEqual(['fr', 'en']);
    expect(voices.lines.existing.file).toEqual('old.mp3');
    const narration = json(published[contentKey(course, 'en')]);
    const clip = narration.clips[job.estimate.examples[0]!];
    expect(clip).toMatch(/^assets\/audio\/studio\/.+\.wav$/);
    expect(new TextDecoder().decode((files.get(clip.slice(7)) as ArrayBuffer).slice(0, 4))).toBe(
      'RIFF',
    );
    expect((await post('estimate', { ...selection, limit: null })).json.data.existing).toBe(2);
    expect(
      (await post('estimate', { ...selection, mode: 'regenerate', limit: null })).json.data
        .existing,
    ).toBe(2);
    expect(h.openrouter.calls).toHaveLength(2);
  });
  it('can stop early to release only successful clips and preserve unrelated lines', async () => {
    const job = await start({ ...selection, parts: ['dialogue'], mode: 'regenerate', limit: 4 });
    const playing = await advance(job);
    const review = await advance(playing, 'review');
    expect(review).toMatchObject({ done: 1, phase: 'review' });
    await advance(review, 'publish');
    const doc = json('index.json');
    const key = contentKey(course);
    expect(doc.studioAudioBases[key]).toEqual(index[key]);
    const manifest = json(doc.files[key]);
    expect(manifest.lines.existing.file).toBe('old.mp3');
    expect(Object.keys(manifest.lines)).toHaveLength(2);
    expect(h.openrouter.calls).toHaveLength(1);
  });

  it('blocks global overspending even if the cap changed after confirmation', async () => {
    const job = await start();
    const unlimited = { capUsd: null, alertUsd: null };
    const policy = {
      global: { capUsd: 0.1, alertUsd: null },
      account: unlimited,
      economyUsd: null,
      device: unlimited,
      users: {},
      devices: {},
    };
    const saved = await h.call('/v1/admin/spending', {
      method: 'PUT',
      token,
      body: { policy, revision: null },
    });
    expect(saved.status).toBe(200);
    h.db.seed('ai_requests', [
      {
        id: crypto.randomUUID(),
        user_id: null,
        created_at: new Date().toISOString(),
        estimated_cost_usd: 0.1,
        redacted_log: null,
      },
    ]);
    const result = await post('action', { id: job.id, revision: 0, action: 'generate' });
    expect(result.json.error.code).toBe('precondition_failed');
    expect(h.openrouter.calls).toHaveLength(0);
    expect(await advance(job, 'discard')).toMatchObject({ phase: 'discarded' });
  });
  it('retains the original on a failed regeneration and refuses to publish a stale release', async () => {
    const regen: StudioAudioSelection = { ...selection, parts: ['dialogue'], mode: 'regenerate' };
    const job = await start(regen);
    const copy = files.get('index.json');
    h.openrouter.speech = () => ({
      status: 503,
      body: { error: { message: 'temporary', code: 503 } },
    });
    const review = await advance(job);
    expect(review).toMatchObject({ failed: 1, phase: 'review', samples: [] });
    expect(h.openrouter.calls).toHaveLength(1);
    expect(
      (await post('action', { id: job.id, revision: 1, action: 'publish' })).status,
    ).toBeGreaterThanOrEqual(400);
    await advance(review, 'discard');
    expect(files.get('index.json')).toEqual(copy);
    h.openrouter.speech = playable;
    const fresh = await advance(await start(regen));
    files.set(
      'index.json',
      JSON.stringify({
        schemaVersion: 1,
        files: { ...index, [contentKey(course)]: 'content/voices/changed.json' },
      }),
    );
    expect((await post('action', { id: fresh.id, revision: 1, action: 'publish' })).status).toBe(
      409,
    );
    expect(json('index.json').files[contentKey(course)]).toBe('content/voices/changed.json');
  });
});
