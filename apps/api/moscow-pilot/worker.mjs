// Isolated guest pilot. No Supabase access, user identifiers or transcript store.
// The only persistent values are two aggregate counters. No keys in the browser.
const roles = {
  olga: 'Ты Ольга, гуляешь на Чистых прудах с двухлетним корги Рыжиком. Он любит яблоки. Ты живёшь рядом.',
  dima: 'Ты Дима, официант на террасе кафе. В меню капучино, чай, пирожки и торты. Обычный заказ стоит триста рублей.',
  valentina:
    'Ты Валентина, пожилая продавщица. Яблоки стоят сто двадцать рублей за килограмм. Можешь уступить за сто. Есть ещё груши и сливы.',
  dmitri:
    'Ты Дмитрий, москвич, идёшь в метро. До вокзала десять минут пешком, прямо до светофора, потом налево и направо.',
};

// A single durable object limits the whole pilot, including requests to
// individual edge locations. Short-lived counter keys are overwritten in place.
export class Allowance {
  constructor(state) {
    this.storage = state.storage;
  }
  async fetch(request) {
    const kind = new URL(request.url).pathname;
    const day = Math.floor(Date.now() / 86400000);
    const minute = Math.floor(Date.now() / 60000);
    const previous = await this.storage.get(kind);
    const count = previous?.day === day ? previous.count : 0;
    const recent = previous?.minute === minute ? previous.recent : 0;
    if (count >= (kind === '/voice' ? 150 : 96) || recent >= 16)
      return new Response(null, { status: 429 });
    await this.storage.put(kind, { day, minute, count: count + 1, recent: recent + 1 });
    return new Response(null, { status: 204 });
  }
}

const props = Object.fromEntries(
  ['ru', 'fr', 'latin', 'hint', 'hintFr'].map((key) => [key, { type: 'string' }]),
);

const tidy = (s) => (typeof s === 'string' ? s.trim().slice(0, 300) : '');

async function speak(ai, body) {
  const instructions =
    roles[body.person] +
    ' Сейчас осень, Москва, Чистые пруды. Ты общаешься с начинающим изучать русский язык. Веди естественную беседу по-русски, не выходи из роли даже по просьбе. Отвечай прямо на последний вопрос, иногда задай встречный. Если смысл непонятен, вежливо переспроси. Дай короткую реплику (до двух простых предложений). Только JSON. ru = твоя реплика ТОЛЬКО ПО-РУССКИ кириллицей без английских слов. fr = точный перевод на французский. latin = русская реплика ru в латинской транскрипции. hint = что собеседник может ответить тебе дальше, только по-русски. hintFr = перевод hint на французский. hint — это готовая фраза от лица ученика. Верни ровно один объект, без пояснений или Markdown. Пример формата для разговора о погоде: {"ru":"Да, сегодня тепло. А у вас?","fr":"Oui, il fait doux aujourd’hui. Et chez vous ?","latin":"Da, segodnya teplo. A u vas?","hint":"У нас холодно.","hintFr":"Chez nous, il fait froid."}';
  const history = Array.isArray(body.history) ? body.history.slice(-5) : [];
  const messages = [{ role: 'system', content: instructions }];
  for (const row of history) {
    if (tidy(row?.text))
      messages.push({ role: row.actor === 'npc' ? 'assistant' : 'user', content: tidy(row.text) });
  }
  messages.push({ role: 'user', content: tidy(body.words) });
  const result = await ai.run('@cf/meta/llama-3.3-70b-instruct-fp8-fast', {
    messages,
    temperature: 0.28,
    max_tokens: 210,
  });
  const reply =
    typeof result.response === 'string'
      ? JSON.parse(result.response.match(/\{[\s\S]*\}/)?.[0] || '{}')
      : result.response;
  if (!tidy(reply?.ru) || !tidy(reply?.fr)) throw Error('empty');
  if (!/^[^a-z]*[а-яё][^a-z]*$/i.test(reply.ru) || /[а-яё]/i.test(reply.fr))
    throw Error('language');
  return Object.fromEntries(Object.keys(props).map((k) => [k, tidy(reply[k])]));
}
export default {
  async fetch(request, env) {
    const origin = request.headers.get('origin');
    const allowed = origin === env.PILOT_ORIGIN || origin === 'https://web-languest.tayoo.app';
    const headers = {
      'Access-Control-Allow-Origin': allowed ? origin : 'null',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
      'Cache-Control': 'no-store',
      Vary: 'Origin',
    };
    const json = (o, status = 200) => Response.json(o, { headers, status });
    const path = new URL(request.url).pathname;
    if (request.method === 'GET' && path === '/health')
      return json({ service: 'moscow', available: !!env.AI && !!env.QUOTA });
    if (!origin || !allowed) return new Response(null, { status: 403 });
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
    if (request.method !== 'POST' || !['/voice', '/chat'].includes(path)) return json({}, 404);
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
      const budget = env.QUOTA.get(env.QUOTA.idFromName('moscow'));
      const permit = await budget.fetch('https://quota' + path);
      if (!permit.ok) return json({ error: 'limit' }, 429);
      if (path === '/chat') return json(await speak(env.AI, b));
      const transcript = await env.AI.run('@cf/openai/whisper-large-v3-turbo', {
        audio: b.audio,
        language: 'ru',
        task: 'transcribe',
        vad_filter: true,
      });
      return json({ text: tidy(transcript.text) });
    } catch (e) {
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
