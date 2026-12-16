import assert from 'node:assert/strict';
import test from 'node:test';
import worker, { Allowance } from './worker.mjs';

const origin = 'https://pilot.example';
const sample = {
  ru: 'Его зовут Рыжик.',
  fr: 'Il s’appelle Ryjik.',
  latin: 'Yego zovut Ryzhik.',
  hint: 'А сколько ему лет?',
  hintFr: 'Et quel âge a-t-il ?',
};

function fixture() {
  const calls = [];
  const storage = new Map();
  const gate = new Allowance({
    storage: { get: (k) => storage.get(k), put: (k, v) => storage.set(k, v) },
  });
  const env = {
    PILOT_ORIGIN: origin,
    AI: {
      async run(name, data) {
        calls.push({ name, data });
        return data.audio
          ? { text: 'Капучино, пожалуйста.' }
          : { response: JSON.stringify(sample) };
      },
    },
    QUOTA: { idFromName: () => 0, get: () => ({ fetch: (url) => gate.fetch(new Request(url)) }) },
  };
  const post = (path, body, from = origin) =>
    worker.fetch(
      new Request('https://api.example' + path, {
        method: 'POST',
        headers: { 'content-type': 'application/json', origin: from },
        body: JSON.stringify(body),
      }),
      env,
    );
  return { env, post, storage, calls };
}

test('a guest conversation uses bounded context and persists aggregate counts only', async () => {
  const { post, storage, calls } = fixture();
  const history = Array.from({ length: 12 }, (_, i) => ({
    actor: i % 2 ? 'npc' : 'user',
    text: 'Сообщение ' + i,
  }));
  const response = await post('/chat', {
    person: 'olga',
    words: 'Как зовут вашу собаку?',
    history,
  });
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('Access-Control-Allow-Origin'), origin);
  assert.deepEqual(await response.json(), sample);
  const messages = calls[0].data.messages;
  assert.equal(messages.length, 7);
  assert.match(messages[0].content, /Рыжик/);
  assert.deepEqual(messages[1], { role: 'assistant', content: 'Сообщение 7' });
  assert.equal(messages.at(-1).role, 'user');
  assert.deepEqual([...storage.keys()], ['/chat']);
  assert.deepEqual(Object.keys(storage.get('/chat')).sort(), ['count', 'day', 'minute', 'recent']);
});

test('live app and private preview can both preflight the microphone, lookalike origins cannot', async () => {
  const { env, calls } = fixture();
  const live = 'https://web-languest.tayoo.app';
  for (const from of [origin, live, live + '.example', 'null']) {
    const request = new Request('https://api.example/voice', {
      method: 'OPTIONS',
      headers: { origin: from },
    });
    const response = await worker.fetch(request, env);
    const allowed = from === origin || from === live;
    assert.equal(response.status, allowed ? 204 : 403);
    assert.equal(response.headers.get('Access-Control-Allow-Origin'), allowed ? from : null);
  }
  assert.equal(calls.length, 0);
});

test('foreign origins, invalid residents and malformed audio never invoke AI', async () => {
  const { post, calls, storage } = fixture();
  assert.equal(
    (await post('/chat', { person: 'olga', words: 'да' }, 'https://elsewhere.example')).status,
    403,
  );
  assert.equal((await post('/chat', { person: 'constructor', words: 'нет' })).status, 400);
  assert.equal((await post('/voice', { audio: 'incomplete' })).status, 400);
  assert.equal(storage.size, 0);
  assert.equal(calls.length, 0);
});

test('voice uses the Russian recognizer and has a separate allowance', async () => {
  const { post, calls, storage } = fixture();
  storage.set('/chat', { day: Math.floor(Date.now() / 86400000), count: 96 });
  assert.equal((await post('/chat', { person: 'dima', words: 'Привет!' })).status, 429);
  const audio = 'UklGR' + 'A'.repeat(1019);
  const response = await post('/voice', { audio });
  assert.deepEqual(await response.json(), { text: 'Капучино, пожалуйста.' });
  assert.equal(calls.length, 1);
  assert.equal(calls[0].data.language, 'ru');
  assert.equal(calls[0].data.audio, audio);
  assert.equal(storage.get('/voice').count, 1);
});

test('an incorrectly mixed-language model response is never taught to the learner', async () => {
  const { post, env } = fixture();
  env.AI.run = async () => ({ response: { ...sample, ru: 'Yes, его зовут Рыжик.' } });
  const response = await post('/chat', { person: 'olga', words: 'Это Рыжик?' });
  assert.equal(response.status, 503);
  assert.equal((await response.json()).error, 'language');
});

test('Russian proper names in a translation preserve both spoken lines', async () => {
  const { post, env, storage } = fixture();
  env.SPEECH_SIGNING_KEY = 'test';
  env.AI.run = async () => ({ response: { ...sample, fr: 'Il s’appelle Рыжик.' } });
  const response = await post('/chat', { person: 'olga', words: 'Как его зовут?' });
  const { fr, speech, hintSpeech } = await response.json();
  assert.equal(fr, 'Il s’appelle Ryjik.');
  assert.equal(speech.role, 'olga');
  assert.equal(hintSpeech.role, 'hint');
  assert.equal(storage.get('/chat').count, 1);
});

test('malformed hints get a single budgeted retry before signing', async () => {
  const { post, env, storage } = fixture();
  let runs = 0;
  env.AI.run = async () => ({ response: ++runs === 1 ? { ...sample, hint: 'Yes' } : sample });
  const result = await post('/chat', { person: 'olga', words: 'Привет!' });
  assert.deepEqual(await result.json(), sample);
  assert.equal(storage.get('/chat').count, 2);
});

test('all district residents are registered on the guest service', async () => {
  const response = await worker.fetch(new Request('https://api.test/health'), fixture().env);
  assert.equal((await response.json()).residents, 45);
});
