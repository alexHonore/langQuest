import { admit, Refused, reserve } from './budget.mjs';
import prompts from '../src/services/narration-phrases.json' with { type: 'json' };
import words from './words.json' with { type: 'json' };
import profiles from './profiles.json' with { type: 'json' };

// The model of every clip that is stored and heard again: the scripted lines,
// the words, the narration. Their recordings were made with it.
const model = 'google/gemini-3.8-flash-tts';
// The model of a resident's own reply or hint: the learner is waiting on it
// and it is never stored. The same named voices on Google's lighter model. On
// 2026-12-26 its clip of one line was whole after 0.96 to 1.22 s in four
// tries, against 2.58 to 2.80 s for the model above, and cost a fifth less
// (docs/provider-matrix/reply-speed-2026-12-25.md).
const live = 'google/gemini-3.8-flash-lite-tts';
import city from './city.json' with { type: 'json' };
const roles = {
  ...Object.fromEntries(Object.entries(city.roles).map(([id, row]) => [id, row[2]])),
  olga: 'Aoede',
  dima: 'Orus',
  valentina: 'Aoede',
  dmitri: 'Orus',
  hint: 'Puck',
};
const utf8 = new TextEncoder();
const hex = (buffer) =>
  Array.from(new Uint8Array(buffer), (v) => v.toString(16).padStart(2, '0')).join('');
const hash = async (text) => hex(await crypto.subtle.digest('SHA-256', utf8.encode(text)));

// Only an exact, authored entry is eligible for shared storage. The client
// never chooses a prompt, voice, model, storage key or synthesis parameters.
export async function approvedClip(body) {
  if (typeof body?.text !== 'string' || body.text.length > 1200) return;
  const text = body.text.trim();
  if (!text) return;
  if (body.kind === 'moscow' && Object.hasOwn(city.audio, text)) {
    return {
      text,
      voice: city.audio[text],
      group: 'moscow/ru',
      instructions:
        'Speak naturally in standard Moscow Russian. Say the sentence exactly once without explanation.',
    };
  }
  if (body.kind === 'word' && typeof body.track === 'string') {
    const track = body.track === 'chinese-mandarin' ? 'chinese-simplified' : body.track;
    if (!Object.hasOwn(words, track) || !words[track].includes(text)) return;
    // Spelling alone can trigger the French readings /ɥit/ and /nœf/.
    if (track === 'haitian-creole' && (text === 'uit' || text === 'nèf')) {
      return {
        text,
        reading: text === 'uit' ? 'Wit' : 'Nèf',
        voice: 'Kore',
        group: 'word/' + track,
        instructions:
          'Pale kreyòl ayisyen natif natal Pòtoprens. Read the number once. ' +
          (text === 'uit'
            ? 'Use [wit] with /w/ as in water.'
            : 'Use [nɛf] with unrounded /ɛ/ as in English left.'),
      };
    }
    const [voice, variety] = profiles[track];
    return {
      text,
      voice,
      group: 'word/' + track,
      instructions:
        variety +
        '. Read this vocabulary item clearly and naturally for a beginner. Say it once, without explanation.',
    };
  }
  if (body.kind === 'narration' && (body.language === 'en' || body.language === 'fr')) {
    if (!prompts[body.language].includes((await hash(text)).slice(0, 32))) return;
    const variety = body.language === 'en' ? 'American English' : 'French from France';
    return {
      text,
      voice: 'Sulafat',
      group: 'narration/' + body.language,
      instructions:
        variety + '. Warm, clear and natural teaching voice. Read the whole prompt once.',
    };
  }
}

// Short-lived authorization for a character's own reply or suggested answer.
// Only AI-generated text is signed. No learner submission enters this cache.
async function signingKey(secret) {
  return crypto.subtle.importKey(
    'raw',
    utf8.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign', 'verify'],
  );
}
const message = (role, text, expires) =>
  utf8.encode(JSON.stringify(['moscow-v1', role, text, expires]));
export async function ticket(secret, role, text) {
  if (!secret || !text || !/^[^a-z]*[а-яё][^a-z]*$/i.test(text)) return;
  const expires = Date.now() + 60 * 60 * 1000;
  const signature = await crypto.subtle.sign(
    'HMAC',
    await signingKey(secret),
    message(role, text, expires),
  );
  return { role, expires, signature: hex(signature) };
}

export async function privateClip(secret, body) {
  const { text, ticket: grant } = body ?? {};
  if (!secret || !grant || typeof text !== 'string' || text.length > 300) return;
  const { role, expires, signature } = grant;
  if (
    typeof role !== 'string' ||
    !Object.hasOwn(roles, role) ||
    !Number.isSafeInteger(expires) ||
    Date.now() > expires ||
    typeof signature !== 'string' ||
    !/^[0-9a-f]{64}$/.test(signature)
  )
    return;
  const bytes = Uint8Array.from(signature.match(/../g), (s) => parseInt(s, 16));
  if (
    !(await crypto.subtle.verify(
      'HMAC',
      await signingKey(secret),
      bytes,
      message(role, text, expires),
    ))
  )
    return;
  return {
    text,
    voice: roles[role],
    instructions: 'Native Russian from Moscow. Speak warmly, with a natural conversational rhythm.',
  };
}

// 24 kHz mono signed PCM. Keep soft consonants, a short lead-in and at least
// 240 ms of release. Never promote an error page or silent result to permanent audio.
export function finishPCM(raw) {
  if (raw.byteLength % 2 || raw.byteLength < 4800 || raw.byteLength > 48000 * 65)
    throw Error('length');
  const s = new Int16Array(raw);
  const first = s.findIndex((x) => Math.abs(x) > 40);
  const last = s.findLastIndex((x) => Math.abs(x) > 40);
  if (first < 0 || last - first < 1200 || !s.some((x) => Math.abs(x) > 820)) throw Error('silent');
  const start = Math.max(0, first - 1440);
  const pcm = new Int16Array(last + 1 - start + 5760);
  pcm.set(s.subarray(start, start + pcm.length));
  return pcm.buffer;
}

// The time one voice has, whoever speaks it. The app stops waiting after 42 s
// (`course_speech.dart`), so a voice that takes longer is heard by nobody.
const patience = 35000;

// `by` is the model asked. Left out, the model of the stored clips: only a
// resident's own reply is asked of another one (see `spoken`). `within` is the
// time the request has.
export async function generate(env, clip, request = fetch, by = model, within = patience) {
  const response = await request('https://openrouter.ai/api/v1/audio/speech', {
    method: 'POST',
    redirect: 'manual',
    signal: AbortSignal.timeout(within),
    headers: {
      'Content-Type': 'application/json',
      Authorization: 'Bearer ' + env.OPENROUTER_API_KEY,
    },
    body: JSON.stringify({
      model: by,
      voice: clip.voice,
      response_format: 'pcm',
      instructions: clip.instructions,
      input:
        clip.group?.startsWith('word/') && !/[.!?؟。]$/.test(clip.text)
          ? (clip.reading ?? clip.text) + '.'
          : clip.text,
    }),
  }).catch((error) => {
    throw Error(error.name === 'TimeoutError' ? 'timeout' : 'transport');
  });
  const mime = response.headers.get('content-type') || '';
  if (
    !response.ok ||
    !/^audio\/pcm\b/i.test(mime) ||
    /rate=(?!24000\b)|channels=(?!1\b)/i.test(mime)
  )
    // The status stays inside the Worker: it only tells `spoken` whether
    // another model could answer.
    throw Object.assign(Error('provider'), { status: response.status });
  // The lighter model sends its sound while it is made, so an OK answer can
  // stop arriving midway. Named like the same failure before the answer, and
  // marked: the host was reached, it is the clip that was cut.
  const raw = await response.arrayBuffer().catch((error) => {
    throw Object.assign(Error(error.name === 'TimeoutError' ? 'timeout' : 'transport'), {
      midway: true,
    });
  });
  return finishPCM(raw);
}

// What the model of the stored clips can heal when the lighter one fails: the
// request or the voice was refused, the provider failed or was busy, what came
// back was not usable sound, or the clip was cut while it arrived. Not the
// account's own state (key, balance), which is the same for every model, nor a
// request that was too large or ran out of time. A host that is not reached is
// not asked again either, as before: a second attempt is charged like the first.
const heals = (error) =>
  error.message === 'silent' ||
  error.message === 'length' ||
  (error.message === 'transport' && error.midway === true) ||
  (error.message === 'provider' && ![401, 402, 403, 408, 413].includes(error.status));

// The least time the safety net is given. The model of the stored clips took
// 2.6 to 2.8 s for a short line (2026-12-26); a long one takes longer. With
// less than this left it is not asked: its clip would come for nobody.
const least = 10000;

// A resident's own reply or hint, asked of the lighter model first, once. The
// two attempts share the time one voice has: the safety net gets what is left.
async function spoken(env, actor, clip) {
  const began = Date.now();
  const left = () => patience - (Date.now() - began);
  try {
    return await generate(env, clip, fetch, live);
  } catch (error) {
    if (!heals(error) || left() < least) throw error;
    // The safety net is a paid attempt of its own: authorized and recorded
    // like any other, within the place this voice already holds.
    await reserve(env, actor, 'speech', clip.text.length);
    // For whoever watches the Worker: why the safety net spoke this line.
    // The kind of failure only, never a word of the conversation.
    console.warn(
      'turn-audio: no voice from the lighter model (' +
        error.message +
        (error.status ? ' ' + error.status : '') +
        (error.midway ? ' midway' : '') +
        '), the model of the stored clips speaks it',
    );
    return generate(env, clip, fetch, model, Math.max(1, left()));
  }
}

const audio = (bytes, source) =>
  new Response(bytes, {
    headers: {
      'Content-Type': 'audio/pcm;rate=24000;channels=1',
      'X-Voice-Source': source,
      'Cache-Control': 'no-store',
    },
  });

// Calls go through a single Durable Object per clip only on a cache miss.
// Concurrent listeners wait for the same promise, including the R2 write.
// R2 is strongly consistent. Read errors must never trigger a paid cache miss.
export async function sharedAudio(env, clip, actor) {
  const key =
    'natural/v1/' + clip.group + '/' + (await hash(JSON.stringify([clip.voice, clip.text])));
  const stored = await env.COURSE_AUDIO.get(key).catch(() => {
    throw Error('storage');
  });
  if (stored) return audio(stored.body, 'stored');
  const id = env.QUOTA.idFromName(key);
  const body = JSON.stringify({ key, clip, actor: clip.group === 'moscow/ru' ? actor : undefined });
  // A disconnect invalidates a Durable Object stub. Get a fresh stub and
  // re-enter the same object, which always checks storage before synthesis.
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      return await env.QUOTA.get(id).fetch('https://internal/render', { method: 'POST', body });
    } catch (error) {
      if (attempt || error.overloaded) throw Error('coordination');
      await new Promise((resolve) => setTimeout(resolve, 150));
    }
  }
}

export class ClipWriter {
  constructor(env, synth = generate) {
    this.env = env;
    this.synth = synth;
  }

  async render(key, clip, actor) {
    const waiting = !!this.pending;
    this.pending ??= this.create(key, clip, actor).finally(() => {
      this.pending = null;
    });
    let result;
    try {
      result = await this.pending;
    } catch (error) {
      // Never report the first listener's personal ceiling to a different
      // learner waiting on the same public line.
      if (error instanceof Refused) {
        if (waiting && [401, 403, 429].includes(error.status)) return this.render(key, clip, actor);
        return error.response();
      }
      // Retain only the failure category. Neither input nor upstream errors
      // containing text, metadata or credentials belong in logs or responses.
      const reason = ['provider', 'silent', 'length', 'timeout', 'transport'].includes(
        error.message,
      )
        ? error.message
        : 'storage';
      return new Response(null, { status: 503, headers: { 'X-Voice-Error': reason } });
    }
    if (!result) return new Response(null, { status: 429 });
    return audio(result.bytes.slice(0), waiting ? 'joined' : result.source);
  }

  async create(key, clip, actor) {
    const store = this.env.COURSE_AUDIO;
    const found = await store.get(key);
    if (found) return { bytes: await found.arrayBuffer(), source: 'stored' };
    const gate = this.env.QUOTA.get(this.env.QUOTA.idFromName('course-limits'));
    // A Moscow line is charged to its listener, who is verified before the
    // shared allowance is touched. Course lines are public and only gated.
    const admitted =
      clip.group === 'moscow/ru'
        ? await admit(this.env, actor, gate, '/course', 'speech', clip.text.length)
        : (await gate.fetch('https://internal/course')).ok;
    if (!admitted) return;
    const bytes = await this.synth(this.env, clip);
    const saved = await store.put(key, bytes, {
      onlyIf: new Headers({ 'If-None-Match': '*' }),
      httpMetadata: { contentType: 'audio/pcm;rate=24000;channels=1' },
      customMetadata: { model, voice: clip.voice },
    });
    if (saved) return { bytes, source: 'created' };
    return { bytes: await (await store.get(key)).arrayBuffer(), source: 'stored' };
  }
}

export async function serveSpeech(env, path, body, headers, actor) {
  try {
    const clip =
      path === '/course-audio'
        ? await approvedClip(body)
        : await privateClip(env.SPEECH_SIGNING_KEY, body);
    if (!clip) return new Response(null, { status: 403, headers });
    if (!env.OPENROUTER_API_KEY) throw Error('configuration');
    let result;
    if (clip.group) {
      result = await sharedAudio(env, clip, actor);
    } else {
      const gate = env.QUOTA.get(env.QUOTA.idFromName('moscow'));
      // 'live': the attempt is priced as the lighter model that is asked first.
      if (!(await admit(env, actor, gate, '/turn-audio', 'speech', clip.text.length, 'live')))
        return new Response(null, { status: 429, headers });
      result = audio(await spoken(env, actor, clip), 'private');
    }
    const res = new Response(result.body, result);
    for (const [k, v] of Object.entries(headers)) res.headers.set(k, v);
    return res;
  } catch (error) {
    if (error instanceof Refused) return error.response(headers);
    const reason = [
      'provider',
      'silent',
      'length',
      'timeout',
      'transport',
      'storage',
      'coordination',
      'configuration',
    ].includes(error.message)
      ? error.message
      : 'unavailable';
    return new Response(null, { status: 503, headers: { ...headers, 'X-Voice-Error': reason } });
  }
}
