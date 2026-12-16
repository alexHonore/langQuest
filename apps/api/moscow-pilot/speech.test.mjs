import test from 'node:test';
import assert from 'node:assert/strict';
import { approvedClip, ClipWriter, generate, privateClip, sharedAudio, ticket } from './speech.mjs';
import worker from './worker.mjs';

const word = { kind: 'word', track: 'french', text: 'lundi' };
const origin = 'https://web-languest.tayoo.app';
const post = (env, path, data) =>
  worker.fetch(
    new Request('https://api.test/' + path, {
      method: 'POST',
      headers: { origin, 'content-type': 'application/json' },
      body: JSON.stringify(data),
    }),
    env,
  );

function fixture(synthesize) {
  const files = new Map(),
    objects = new Map();
  let calls = 0;
  const env = {
    COURSE_AUDIO: {
      async get(key) {
        if (files.has(key)) return { body: files.get(key), arrayBuffer: () => files.get(key) };
      },
      async put(key, bytes, options) {
        assert.equal(options.onlyIf.get('If-None-Match'), '*');
        assert.equal(files.has(key), false);
        files.set(key, bytes.slice(0));
        return {};
      },
    },
    QUOTA: {
      idFromName: (key) => key,
      get(key) {
        if (key === 'course-limits')
          return { fetch: async () => new Response(null, { status: 204 }) };
        if (!objects.has(key))
          objects.set(
            key,
            new ClipWriter(env, async (...args) => {
              calls++;
              await new Promise((r) => setTimeout(r, 8));
              return synthesize(...args);
            }),
          );
        return {
          fetch(url, init) {
            const data = JSON.parse(init.body);
            return objects.get(key).render(data.key, data.clip);
          },
        };
      },
    },
  };
  return { env, files, objects, calls: () => calls };
}

test('published word allowlist includes region and script, English narration must be authored', async () => {
  const clip = await approvedClip(word);
  assert.equal(clip.text, 'lundi');
  assert.equal(clip.group, 'word/french');
  assert.ok(
    (await approvedClip({ kind: 'narration', language: 'en', text: 'What do you answer?' })).group,
  );
  for (const invalid of [
    { ...word, track: 'constructor' },
    { ...word, track: 'english' },
    { ...word, text: 'lundi. another phrase' },
    { kind: 'narration', language: 'en', text: 'Unpublished personal data' },
    { kind: 'narration', language: 'fr', text: 'What do you answer?' },
  ]) {
    assert.equal(await approvedClip(invalid), undefined);
    assert.equal((await post({}, 'course-audio', invalid)).status, 403);
  }
});

test('concurrent first plays share creation and a fresh object serves identical audio from R2', async () => {
  const f = fixture(async () => new Uint8Array([42, 8]).buffer);
  const c = await approvedClip(word);
  const first = await Promise.all(Array.from({ length: 6 }, () => sharedAudio(f.env, c)));
  assert.equal(f.calls(), 1);
  assert.equal(f.files.size, 1);
  assert.equal(first.filter((r) => r.headers.get('X-Voice-Source') === 'created').length, 1);
  f.objects.clear();
  const again = await sharedAudio(f.env, c);
  assert.equal(again.headers.get('X-Voice-Source'), 'stored');
  for (const r of [...first, again])
    assert.deepEqual([...new Uint8Array(await r.arrayBuffer())], [42, 8]);
  assert.equal(f.calls(), 1);
  const word2 = { kind: 'word', text: 'zero' };
  for (const track of ['english', 'italian'])
    await sharedAudio(f.env, await approvedClip({ ...word2, track }));
  assert.equal(f.calls(), 3);
});

test('provider failure is retryable and storage read errors never cause a paid miss', async () => {
  const f = fixture(async () => {
    if (f.calls() === 1) throw Error('transient');
    return new Uint8Array([42]).buffer;
  });
  const c = await approvedClip(word);
  assert.equal((await sharedAudio(f.env, c)).status, 503);
  assert.equal(f.files.size, 0);
  await sharedAudio(f.env, c);
  f.env.COURSE_AUDIO.get = async () => {
    throw Error('storage');
  };
  await assert.rejects(sharedAudio(f.env, c), /storage/);
  assert.equal(f.calls(), 2);
});

test('reject invalid media, keep consonants and release before storing', async () => {
  const c = await approvedClip(word);
  const pcm = new Int16Array(8000);
  const render = (type) =>
    generate({}, c, async (url, options) => {
      assert.equal(JSON.parse(options.body).model, 'google/gemini-3.8-flash-tts');
      return new Response(pcm.slice().buffer, { headers: { 'content-type': type } });
    });
  await assert.rejects(render('audio/pcm'), /silent/);
  await assert.rejects(render('text/html'), /provider/);
  await assert.rejects(render('audio/pcm;rate=22050'), /provider/);
  pcm.fill(1000, 2000, 6000);
  pcm[1000] = 41;
  pcm[7999] = -71;
  const result = new Int16Array(await render('audio/pcm;rate=24000;channels=1'));
  assert.equal(result[1000], 41);
  assert.equal(result[7999], -71);
  assert.equal(result.length - 8000, 5760);
});

test('private turns cannot be forged, changed, persisted or reused with another character', async () => {
  const text = 'Его зовут Рыжик.';
  const good = await ticket('test secret', 'olga', text);
  assert.equal((await privateClip('test secret', { text, ticket: good })).voice, 'Aoede');
  const env = { SPEECH_SIGNING_KEY: 'test secret' };
  for (const payload of [
    { text },
    { text: 'Скажите цену.', ticket: good },
    { text, ticket: { ...good, expires: 1 } },
    { text, ticket: { ...good, role: 'dima' } },
  ]) {
    assert.equal((await post(env, 'turn-audio', payload)).status, 403);
    assert.equal((await post(env, 'course-audio', payload)).status, 403);
  }
  assert.equal(await ticket('test secret', 'hint', 'unrelated English'), undefined);
});

test('a disconnect after saving does not bill for a second recording', async () => {
  const f = fixture(async () => new Uint8Array([42]).buffer);
  const get = f.env.QUOTA.get;
  let disconnected = false;
  f.env.QUOTA.get = (key) => ({
    async fetch(...args) {
      const response = await get(key).fetch(...args);
      if (!disconnected && key !== 'course-limits') {
        disconnected = true;
        throw Error('disconnected');
      }
      return response;
    },
  });
  const result = await sharedAudio(f.env, await approvedClip(word));
  assert.equal(result.headers.get('X-Voice-Source'), 'stored');
  assert.equal(f.calls(), 1);
});

test('Moscow only renders published dialogue, mission and project lines with server-selected voices', async () => {
  for (const text of ['Кого нарисуем?', 'Чей это зонт?', 'Чай с мятой', 'Две штуки · 30 ₽']) {
    const clip = await approvedClip({ kind: 'moscow', text, voice: 'UserSelected' });
    assert.equal(clip.group, 'moscow/ru');
    assert.notEqual(clip.voice, 'UserSelected');
  }
  assert.equal(
    await approvedClip({ kind: 'moscow', text: 'Чей это зонт? Extra text.' }),
    undefined,
  );
});

test('one listener at their cap cannot deny another listener the same authored Moscow line', async () => {
  let generated = 0;
  let attempts = 0;
  const env = {
    COURSE_AUDIO: { get: async () => null, put: async () => true },
    QUOTA: {
      idFromName: (key) => key,
      get: () => ({
        async fetch(url, init) {
          if (url.endsWith('/reserve')) {
            attempts++;
            const identity = JSON.parse(init.body);
            assert.equal(identity.task, 'speech');
            if (identity.token === 'resting')
              return Response.json({ details: { reason: 'ai_monthly_rest' } }, { status: 429 });
          }
          return new Response(null, { status: 204 });
        },
      }),
    },
  };
  const writer = new ClipWriter(env, async () => {
    generated++;
    return new ArrayBuffer(8000);
  });
  const clip = { group: 'moscow/ru', text: 'Привет!', voice: 'Aoede' };
  const [paused, allowed] = await Promise.all([
    writer.render('test', clip, { token: 'resting' }),
    writer.render('test', clip, { token: 'allowed' }),
  ]);
  assert.equal(paused.status, 429);
  assert.equal((await paused.json()).error.details.reason, 'ai_monthly_rest');
  assert.equal(allowed.status, 200);
  assert.equal(generated, 1);
  assert.equal(attempts, 2);
});
