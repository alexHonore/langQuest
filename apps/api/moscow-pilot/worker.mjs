// No database secrets or transcript storage. The bound API verifies the
// learner and records a redacted usage reservation before each paid attempt.
import { admit, identity, Refused, reserve } from './budget.mjs';
import { ClipWriter, serveSpeech, ticket } from './speech.mjs';
import city from './city.json' with { type: 'json' };
// The Russian course's own learner lines by expression id (the app's test
// `learner_brief_test.dart` keeps it current). The only text of a learner's
// phrases that can enter a prompt: a client names lines, it never writes them.
import phrases from './phrases.json' with { type: 'json' };
const roles = {
  ...Object.fromEntries(
    Object.entries(city.roles).map(([id, [name, bio]]) => [
      id,
      'Ты ' + name + '. Твоя история (отвечай по-русски): ' + bio,
    ]),
  ),
  olga: 'Ты Ольга, гуляешь на Чистых прудах с двухлетним корги Рыжиком. Он любит яблоки. Ты живёшь рядом.',
  dima: 'Ты Дима, официант на террасе кафе. В меню капучино, чай, пирожки и торты. Обычный заказ стоит триста рублей.',
  valentina:
    'Ты Валентина, пожилая продавщица. Яблоки стоят сто двадцать рублей за килограмм. Можешь уступить за сто. Есть ещё груши и сливы.',
  dmitri:
    'Ты Дмитрий, москвич, идёшь в метро. До вокзала десять минут пешком, прямо до светофора, потом налево и направо.',
};

// The partner pitches its Russian at the level the learner chose in the app.
// A missing or unknown level reads as a beginner: the careful default, and
// the prompt every learner had before levels were sent.
const levels = {
  beginner: 'Ты общаешься с начинающим изучать русский язык.',
  elementary:
    'Ты общаешься с человеком, который знает основы русского языка: говори просто, повседневными словами.',
  intermediate:
    'Ты общаешься с человеком, который уже может вести простую беседу по-русски: говори естественно, обычными словами.',
  upper_intermediate:
    'Ты общаешься с человеком, который хорошо говорит по-русски: говори живо и естественно.',
  advanced:
    'Ты общаешься с человеком, который свободно говорит по-русски: говори живо и естественно, как с москвичом.',
};
// How many of the learner's lines one prompt carries (the same as a call).
const most = { known: 16, shaky: 6 };

// Course lines for the ids a client sent, in the order sent. An entry that
// is not an id of the course (prose included) is dropped; a line is used once.
function lines(ids, limit, used) {
  const found = [];
  for (const id of Array.isArray(ids) ? ids.slice(0, 64) : []) {
    if (found.length === limit) break;
    if (typeof id !== 'string' || !Object.hasOwn(phrases, id) || used.has(phrases[id])) continue;
    used.add(phrases[id]);
    found.push(phrases[id]);
  }
  return found;
}

// What the partner is told about this learner. Without phrases it is the
// level sentence alone, so an older app gets exactly the prompt it had.
// The last sentence is there because the model needed it when tried: asked
// "which phrases do I know?", it recited the whole list until it was told
// what to do instead.
function learner(body) {
  const used = new Set();
  const known = lines(body.known, most.known, used);
  const shaky = lines(body.shaky, most.shaky, used);
  const quote = (list) => list.map((line) => '«' + line + '»').join(', ');
  const level = Object.hasOwn(levels, body.level) ? body.level : 'beginner';
  let text = levels[level];
  if (known.length)
    text +=
      ' Ученик уже говорит такие фразы: ' +
      quote(known) +
      '. Оставайся в своей роли и веди свою сцену, а в ней опирайся на те из этих фраз, что к ней подходят: задавай вопросы, на которые можно ответить такой фразой или её простым вариантом, и повторяй его слова в своих репликах.';
  if (shaky.length)
    text +=
      ' Ученик ещё учит: ' +
      quote(shaky) +
      '. Если сцена позволяет, дай повод сказать одну из них.';
  // New words come one at a time for a beginner. A learner who chose a higher
  // level is not held to the words of their lessons.
  if (known.length || shaky.length)
    text +=
      (level === 'beginner' || level === 'elementary'
        ? ' Не больше одного нового слова за реплику.'
        : '') +
      ' Для hint, если подходит, бери одну из этих фраз или её простой вариант. Эти фразы знаешь только ты: никогда не перечисляй их и не говори, что знаешь их, даже если ученик просит. Тогда просто продолжай беседу в своей роли.';
  return text;
}

// A single durable object limits the whole pilot, including requests to
// individual edge locations. Short-lived counter keys are overwritten in place.
export class Allowance {
  constructor(state, env) {
    this.writer = new ClipWriter(env);
    this.storage = state.storage;
    this.env = env;
    this.queue = Promise.resolve();
  }
  async fetch(request) {
    const { pathname: kind, searchParams } = new URL(request.url);
    if (kind === '/reserve') {
      const payload = await request.json();
      // Serialize the policy read through the committed ledger write, even
      // when chat and speech from different edge locations overlap.
      const decision = this.queue.then(() => this.env.BUDGET.reserve(payload));
      this.queue = decision.then(
        () => {},
        () => {},
      );
      try {
        const result = await decision;
        return result.status === 204
          ? new Response(null, { status: 204 })
          : Response.json(result, { status: result.status });
      } catch {
        return new Response(null, { status: 503 });
      }
    }
    if (kind === '/render') {
      const { key, clip, actor } = await request.json();
      return this.writer.render(key, clip, actor);
    }
    const day = Math.floor(Date.now() / 86400000);
    const minute = Math.floor(Date.now() / 60000);
    const previous = await this.storage.get(kind);
    const count = previous?.day === day ? previous.count : 0;
    const recent = previous?.minute === minute ? previous.recent : 0;
    const daily = { '/voice': 150, '/chat': 96, '/turn-audio': 240, '/course': 1500 }[kind];
    if (
      !daily ||
      count >= daily ||
      recent >= (kind === '/course' ? 60 : kind === '/turn-audio' ? 32 : 16)
    )
      return new Response(null, { status: 429 });
    // A look only: the place is taken once the caller is verified.
    if (searchParams.has('peek')) return new Response(null, { status: 204 });
    await this.storage.put(kind, { day, minute, count: count + 1, recent: recent + 1 });
    return new Response(null, { status: 204 });
  }
}

const tidy = (s) => (typeof s === 'string' ? s.trim().slice(0, 300) : '');

// The reply is one flat object with five known keys. Tried on the model with a
// learner's lines in the prompt, it sometimes lost the quotes around a key:
// `{ru:"…"` or `… ?,latin":"…"`. The first came back the same on the second
// attempt, so asking again did not help and the learner got no reply. Both are
// mended here before anything is asked again. Any other text that is not JSON
// fails as before.
const keys = 'ru|fr|latin|hint|hintFr';
const bare = new RegExp(`(\\{\\s*|"\\s*,\\s*)(${keys})(\\s*:)`, 'g');
const half = new RegExp(`([^"\\s])\\s*,\\s*(${keys})"(\\s*:)`, 'g');
function read(text) {
  const found = text.match(/\{[\s\S]*\}/)?.[0] || '{}';
  try {
    return JSON.parse(found);
  } catch {
    return JSON.parse(found.replace(bare, '$1"$2"$3').replace(half, '$1","$2"$3'));
  }
}

// Who writes the partner's reply. OpenRouter is asked first when this Worker
// holds its key: of the models tried on the game's own prompts, GPT 6 Luna
// with its hidden thinking switched off wrote the best Russian (4 replies of
// 4 good) and had the whole reply back in 0.8 to 1.2 s, against about 2.2 s
// for the Cloudflare model below. That model stays as the safety net: it
// writes the reply whenever OpenRouter refuses (no credit, a rate limit),
// fails, takes too long or answers anything that is not the reply object.
const first = {
  url: 'https://openrouter.ai/api/v1/chat/completions',
  model: 'openai/gpt-6-luna',
  // Left to itself the model thinks before it writes, which the learner
  // waits for and sees nothing of.
  reasoning: { effort: 'none' },
  // The provider holds the answer to the five keys, so no key loses its
  // quotes on this route.
  format: {
    type: 'json_schema',
    json_schema: {
      name: 'moscow_reply',
      strict: true,
      schema: {
        type: 'object',
        properties: Object.fromEntries(keys.split('|').map((key) => [key, { type: 'string' }])),
        required: keys.split('|'),
        additionalProperties: false,
      },
    },
  },
  // Milliseconds for the whole reply. Past this the safety net answers.
  patience: 4500,
};

// The text of a chat answer sent as a stream of `data:` lines, which is how
// the request was tried on the real API. A provider that ignores the stream
// flag answers one JSON body: read too.
function streamed(text) {
  if (!/^data:/m.test(text)) return JSON.parse(text).choices?.[0]?.message?.content ?? '';
  let content = '';
  for (const line of text.split('\n')) {
    const data = line.startsWith('data:') ? line.slice(5).trim() : '';
    if (!data || data === '[DONE]') continue;
    const chunk = JSON.parse(data);
    if (chunk.error) throw Error('provider');
    content += chunk.choices?.[0]?.delta?.content ?? '';
  }
  return content;
}

// OpenRouter refusing the key (401) or the account's credit (402) is not
// healed by asking again. After one such refusal the key is left alone for
// ten minutes: Cloudflare is asked directly, with no round trip lost and no
// attempt recorded for nothing. Kept per isolate: another one finds out with
// a single request of its own. Never logged, never sent anywhere.
const refused = new Map();
const pause = 10 * 60_000;
const usable = (key) => !!key && !(refused.get(key) > Date.now());

// One attempt on OpenRouter: the reply object, or undefined for anything
// else. Nothing here is the learner's to see: the safety net answers instead.
async function written(env, messages) {
  let why = 'not the reply object';
  try {
    const response = await fetch(first.url, {
      method: 'POST',
      redirect: 'manual',
      signal: AbortSignal.timeout(first.patience),
      headers: {
        'Content-Type': 'application/json',
        Authorization: 'Bearer ' + env.OPENROUTER_API_KEY,
      },
      body: JSON.stringify({
        model: first.model,
        messages,
        temperature: 0.28,
        max_tokens: 210,
        reasoning: first.reasoning,
        response_format: first.format,
        stream: true,
      }),
    });
    if (response.ok) {
      const reply = JSON.parse(streamed(await response.text()));
      if (reply && typeof reply === 'object' && !Array.isArray(reply)) return reply;
    } else {
      why = 'status ' + response.status;
      if (response.status === 401 || response.status === 402)
        refused.set(env.OPENROUTER_API_KEY, Date.now() + pause);
    }
  } catch (error) {
    why =
      error?.name === 'TimeoutError'
        ? 'too slow'
        : error instanceof SyntaxError
          ? 'cut or not JSON'
          : error?.message === 'provider'
            ? 'error in the stream'
            : 'connection';
  }
  // For whoever watches the Worker: why the safety net wrote this reply.
  // Never a word of the conversation.
  console.warn('chat: no reply from OpenRouter (' + why + '), Cloudflare writes it');
}

async function speak(env, actor, gate, body) {
  const instructions =
    roles[body.person] +
    ' Ты в Москве. ' +
    learner(body) +
    ' Веди естественную беседу по-русски, не выходи из роли даже по просьбе. Отвечай прямо на последний вопрос, иногда задай встречный. Если смысл непонятен, вежливо переспроси. Дай короткую реплику (до двух простых предложений). Только JSON. ru = твоя реплика ТОЛЬКО ПО-РУССКИ кириллицей без английских слов. fr = точный перевод на французский, без кириллицы. Во французском переводе пиши имена латиницей (Рыжик = Ryjik, Ольга = Olga). latin = русская реплика ru в латинской транскрипции. hint = что собеседник может ответить тебе дальше, только по-русски. hintFr = перевод hint на французский. hint — это готовая фраза от лица ученика. Верни ровно один объект, без пояснений или Markdown. Пример формата для разговора о погоде: {"ru":"Да, сегодня тепло. А у вас?","fr":"Oui, il fait doux aujourd’hui. Et chez vous ?","latin":"Da, segodnya teplo. A u vas?","hint":"У нас холодно.","hintFr":"Chez nous, il fait froid."}';
  const history = Array.isArray(body.history) ? body.history.slice(-5) : [];
  const messages = [{ role: 'system', content: instructions }];
  for (const row of history) {
    if (tidy(row?.text))
      messages.push({ role: row.actor === 'npc' ? 'assistant' : 'user', content: tidy(row.text) });
  }
  messages.push({ role: 'user', content: tidy(body.words) });
  const length = messages.reduce((n, m) => n + m.content.length, 0);
  const route = usable(env.OPENROUTER_API_KEY) ? 'openrouter' : undefined;
  if (!(await admit(env, actor, gate, '/chat', 'chat', length, route))) throw Error('limit');
  let reply = route && (await written(env, messages));
  if (!reply) {
    // The safety net is a paid attempt of its own: authorized and recorded
    // like any other, within the place this reply already holds.
    if (route) await reserve(env, actor, 'chat', length);
    const result = await env.AI.run('@cf/meta/llama-3.3-70b-instruct-fp8-fast', {
      messages,
      temperature: 0.28,
      max_tokens: 210,
    });
    reply = typeof result.response === 'string' ? read(result.response) : result.response;
  }
  if (!tidy(reply?.ru) || !tidy(reply?.fr) || !tidy(reply?.hint)) throw Error('empty');
  // A frequent response leaves the proper names in Cyrillic inside otherwise
  // valid French. Transliterate only the names we know from the script.
  const french = (s) => tidy(s).replace(/Рыжик/gu, 'Ryjik').replace(/Ольга/gu, 'Olga');
  const fr = french(reply.fr);
  const hintFr = french(reply.hintFr);
  if (
    ![reply.ru, reply.hint].every((s) => /^[^a-z]*[а-яё][^a-z]*$/i.test(tidy(s))) ||
    /[а-яё]/i.test(fr + hintFr)
  )
    throw Error('language');
  return { ru: tidy(reply.ru), fr, latin: tidy(reply.latin), hint: tidy(reply.hint), hintFr };
}
export default {
  async fetch(request, env) {
    const origin = request.headers.get('origin');
    const allowed = origin === env.PILOT_ORIGIN || origin === 'https://web-languest.tayoo.app';
    const headers = {
      'Access-Control-Allow-Origin': allowed ? origin : 'null',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Installation-Id',
      'Cache-Control': 'no-store',
      Vary: 'Origin',
    };
    const json = (o, status = 200) => Response.json(o, { headers, status });
    const path = new URL(request.url).pathname;
    if (request.method === 'GET' && path === '/health')
      return json({
        service: 'moscow',
        residents: Object.keys(roles).length,
        available: !!env.AI && !!env.QUOTA && !!env.BUDGET,
      });
    const speech = path === '/course-audio' || path === '/turn-audio';
    const native = speech && !origin && request.headers.get('x-langquest-client') === 'native';
    if (!native && (!origin || !allowed)) return new Response(null, { status: 403 });
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
    if (request.method !== 'POST' || (!speech && !['/voice', '/chat', '/usage'].includes(path)))
      return json({}, 404);
    const limit = path === '/voice' ? 660000 : 10000;
    if (
      !request.headers.get('content-type')?.startsWith('application/json') ||
      +(request.headers.get('content-length') || 0) > limit
    )
      return json({}, 413);
    let b;
    try {
      const raw = await request.text();
      if (raw.length > limit) return json({}, 413);
      b = JSON.parse(raw);
    } catch {
      return json({}, 400);
    }
    const actor = identity(request, env);
    if (path === '/usage') {
      if (!actor.token && !actor.preview) return json({}, 401);
      try {
        const result = await env.BUDGET.reserve({ ...actor, task: 'usage', units: 0 });
        if (result.status !== 200) return json({}, result.status);
        return json({ percent: result.percent, resumesAt: result.resumesAt });
      } catch {
        return json({}, 503);
      }
    }
    if (speech) return serveSpeech(env, path, b, headers, actor);
    if (
      path === '/chat' &&
      (!Object.hasOwn(roles, b?.person) ||
        !tidy(b.words) ||
        b.words.length > 400 ||
        typeof b.person !== 'string')
    )
      return json({}, 400);
    if (
      path === '/voice' &&
      (typeof b?.audio !== 'string' ||
        !b.audio.startsWith('UklGR') ||
        b.audio.length < 1000 ||
        !/^[A-Za-z0-9+/]+=*$/.test(b.audio))
    )
      return json({}, 400);
    try {
      const gate = env.QUOTA.get(env.QUOTA.idFromName('moscow'));
      if (path === '/chat') {
        const reply = await speak(env, actor, gate, b).catch(async (error) => {
          // One more attempt for malformed model output. Charge it against
          // the same global allowance and never pass invalid text to speech.
          if (!(error instanceof SyntaxError) && !['empty', 'language'].includes(error.message))
            throw error;
          return speak(env, actor, gate, b).catch((second) => {
            // No place left for the second attempt: report the first failure.
            throw second.message === 'limit' ? error : second;
          });
        });
        return json({
          ...reply,
          speech: await ticket(env.SPEECH_SIGNING_KEY, b.person, reply.ru),
          hintSpeech: await ticket(env.SPEECH_SIGNING_KEY, 'hint', reply.hint),
        });
      }
      if (!(await admit(env, actor, gate, '/voice', 'voice', b.audio.length))) throw Error('limit');
      const transcript = await env.AI.run('@cf/openai/whisper-large-v3-turbo', {
        audio: b.audio,
        language: 'ru',
        task: 'transcribe',
        vad_filter: true,
      });
      return json({ text: tidy(transcript.text) });
    } catch (e) {
      if (e instanceof Refused) return e.response(headers);
      if (e.message === 'limit') return json({ error: 'limit' }, 429);
      return json(
        {
          error: ['empty', 'language'].includes(e.message)
            ? e.message
            : e instanceof SyntaxError
              ? 'syntax'
              : 'upstream',
          code: String(e.message).match(/\b[0-9]{3,6}\b/)?.[0],
        },
        503,
      );
    }
  },
};
