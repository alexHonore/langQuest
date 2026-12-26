import { describe, expect, it } from 'vitest';
import { OpenRouterClient, OpenRouterError, classifyError } from './client';
import { PricingTable } from './pricing';
import { redactChatRequest, redactErrorMessage } from './redact';
import { acceptsReasoningEffort, modelsAccepting } from './reasoning';
import { chatResponse, jsonResponse, mockFetch, sseResponse, streamedChatEvents } from '../test-support/fakes';
import { base64ToBytes, bytesToBase64, fnv1a64Hex, mp3DurationMs, pcm16DurationMs, pcm16ToWav, redactPii, sha256Hex } from '../util';

const noSleep = async () => {};

const makeClient = (routes: Parameters<typeof mockFetch>[0], extra: Partial<ConstructorParameters<typeof OpenRouterClient>[0]> = {}) => {
  const { fetchImpl, calls } = mockFetch(routes);
  const client = new OpenRouterClient({ apiKey: 'sk-or-test', fetch: fetchImpl, sleep: noSleep, random: () => 0, requestIdFactory: () => 'req-1', ...extra });
  return { client, calls };
};

describe('OpenRouterClient.chatCompletions', () => {
  it('sends the models fallback array, response_format and returns usage/cost', async () => {
    const { client, calls } = makeClient([{ match: (u) => u.endsWith('/chat/completions'), respond: () => chatResponse('{"ok":true}') }]);
    const res = await client.chatCompletions({ models: ['a/one', 'b/two'], messages: [{ role: 'user', content: 'hi' }], responseFormat: { type: 'json_schema', json_schema: { name: 'x', schema: { type: 'object' } } }, temperature: 0.2, maxTokens: 50 });
    expect(calls[0]?.headers.Authorization).toBe('Bearer sk-or-test');
    expect(calls[0]?.headers['X-Request-Id']).toBe('req-1');
    const body = calls[0]?.body as Record<string, unknown>;
    expect(body.models).toEqual(['a/one', 'b/two']);
    expect(body.model).toBeUndefined();
    expect(body.response_format).toMatchObject({ type: 'json_schema' });
    expect(body.temperature).toBe(0.2);
    expect(body.max_tokens).toBe(50);
    expect(res.content).toBe('{"ok":true}');
    expect(res.usage.inputTokens).toBe(100);
    expect(res.usage.reportedCostUsd).toBe(0.00005);
    expect(res.estimatedCostUsd).toBe(0.00005);
    expect(res.fallbackIndex).toBe(0);
  });

  it('drops an invalid model id (400 up-front rejection, as OpenRouter does live) and retries with the rest', async () => {
    let n = 0;
    const { client, calls } = makeClient([
      {
        match: (u) => u.endsWith('/chat/completions'),
        respond: () => {
          n += 1;
          return n === 1 ? jsonResponse({ error: { message: 'bogus/does-not-exist is not a valid model ID', code: 400 } }, 400) : chatResponse('ok', 'anthropic/claude-haiku-5.5');
        },
      },
    ]);
    const res = await client.chatCompletions({ models: ['bogus/does-not-exist', 'anthropic/claude-haiku-5.5'], messages: [{ role: 'user', content: 'x' }] });
    expect(calls).toHaveLength(2);
    expect((calls[1]?.body as Record<string, unknown>).model).toBe('anthropic/claude-haiku-5.5');
    expect(res.model).toBe('anthropic/claude-haiku-5.5');
    expect(res.fallbackIndex).toBe(1);
    expect(res.attempts).toBe(2);
  });

  it('sends at most three models (OpenRouter rejects more) and slides the fourth in when the head is dropped', async () => {
    let n = 0;
    const { client, calls } = makeClient([
      {
        match: (u) => u.endsWith('/chat/completions'),
        respond: () => {
          n += 1;
          return n === 1 ? jsonResponse({ error: { message: 'a/one is not a valid model ID', code: 400 } }, 400) : chatResponse('ok', 'b/two');
        },
      },
    ]);
    const res = await client.chatCompletions({ models: ['a/one', 'b/two', 'c/three', 'd/four'], messages: [{ role: 'user', content: 'x' }] });
    expect((calls[0]?.body as Record<string, unknown>).models).toEqual(['a/one', 'b/two', 'c/three']);
    expect((calls[1]?.body as Record<string, unknown>).models).toEqual(['b/two', 'c/three', 'd/four']);
    expect(res.fallbackIndex).toBe(1);
  });

  it('retries 429/5xx with bounded backoff, then advances to the next model', async () => {
    let n = 0;
    const sleeps: number[] = [];
    const { client, calls } = makeClient(
      [
        {
          match: (u) => u.endsWith('/chat/completions'),
          respond: () => {
            n += 1;
            if (n <= 3) return jsonResponse({ error: { message: 'rate limited', code: 429 } }, 429);
            return chatResponse('late', 'b/two');
          },
        },
      ],
      { maxRetries: 2, sleep: async (ms) => void sleeps.push(ms) },
    );
    const res = await client.chatCompletions({ models: ['a/one', 'b/two'], messages: [{ role: 'user', content: 'x' }] });
    expect(sleeps).toEqual([400, 800]);
    expect(calls).toHaveLength(4);
    expect((calls[3]?.body as Record<string, unknown>).model).toBe('b/two');
    expect(res.model).toBe('b/two');
  });

  it('throws a typed error after retries are exhausted on a single model', async () => {
    const { client } = makeClient([{ match: () => true, respond: () => jsonResponse({ error: { message: 'boom', code: 503 } }, 503) }], { maxRetries: 1 });
    await expect(client.chatCompletions({ models: ['a/one'], messages: [{ role: 'user', content: 'x' }] })).rejects.toMatchObject({ kind: 'server_error', status: 503, retryable: true });
  });

  it('does not retry auth errors', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => jsonResponse({ error: { message: 'bad key', code: 401 } }, 401) }]);
    await expect(client.chatCompletions({ models: ['a/one', 'b/two'], messages: [{ role: 'user', content: 'x' }] })).rejects.toMatchObject({ kind: 'auth' });
    expect(calls).toHaveLength(1);
  });

  it('aborts on timeout via AbortController and classifies it', async () => {
    const { fetchImpl } = mockFetch([]);
    const slowFetch = (async (input: RequestInfo | URL, init?: RequestInit) =>
      new Promise<Response>((_, reject) => {
        init?.signal?.addEventListener('abort', () => reject(Object.assign(new Error('aborted'), { name: 'AbortError' })));
      }).catch((e) => {
        void fetchImpl;
        throw e;
      })) as typeof fetch;
    const client = new OpenRouterClient({ apiKey: 'k', fetch: slowFetch, sleep: noSleep, maxRetries: 0, defaultTimeoutMs: 5 });
    await expect(client.chatCompletions({ models: ['a/one'], messages: [{ role: 'user', content: 'x' }] })).rejects.toMatchObject({ kind: 'timeout' });
  });

  it('never retries a timed-out short check and skips already aborted requests', async()=>{
    let requests=0;
    const client=new OpenRouterClient({apiKey:'k',sleep:noSleep,fetch:async (_url,init)=>{
      requests++;
      return new Promise<Response>((_,reject)=>init?.signal?.addEventListener('abort',()=>reject(new Error('aborted'))));
    }});
    const req={models:['google/gemini-3.8-flash','example/fallback'],messages:[],shortCheck:true};
    await expect(client.chatCompletions(req,{timeoutMs:10})).rejects.toMatchObject({kind:'timeout'});
    await expect(client.chatCompletions(req,{signal:AbortSignal.abort()})).rejects.toMatchObject({kind:'timeout'});
    expect(requests).toBe(1);
  });

  it('keeps the short-check deadline active after headers arrive and never retries a stalled body', async () => {
    let requests = 0;
    const client = new OpenRouterClient({
      apiKey: 'k', sleep: noSleep, fetch: async (_url, init) => {
        requests++;
        return new Response(new ReadableStream({
          start(controller) {
            init?.signal?.addEventListener('abort', () => controller.error(new Error('interrupted')));
          },
        }));
      },
    });
    const req = { models: ['google/gemini-3.8-flash', 'example/fallback'], messages: [], shortCheck: true };
    await expect(client.chatCompletions(req, { signal: AbortSignal.timeout(20), timeoutMs: 1000 })).rejects.toMatchObject({ kind: 'timeout' });
    expect(requests).toBe(1);
  });

  it('bounds a provider outage across the entire short-check fallback list', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => jsonResponse({error:{message:'unavailable'}},503) }]);
    const req = { models: ['google/gemini-3.8-flash', 'example/second', 'example/third'], messages: [], shortCheck: true };
    await expect(client.chatCompletions(req, { maxRetries: 1 })).rejects.toMatchObject({ kind: 'server_error' });
    expect(calls).toHaveLength(2);
  });

  it('does not impose Gemini reasoning settings on an operator-selected model', async()=>{
    const {client,calls}=makeClient([{match:()=>true,respond:()=>chatResponse('{}')}]);
    await client.chatCompletions({models:['example/model'],messages:[],shortCheck:true});
    expect(calls[0]?.body).not.toHaveProperty('reasoning');
  });

  it('estimates cost from the pricing table when the provider does not report one', async () => {
    const { client } = makeClient([{ match: () => true, respond: () => jsonResponse({ id: 'g', model: 'anthropic/claude-haiku-5.5', choices: [{ message: { content: 'x' } }], usage: { prompt_tokens: 1000, completion_tokens: 1000 } }) }]);
    const res = await client.chatCompletions({ models: ['anthropic/claude-haiku-5.5'], messages: [{ role: 'user', content: 'x' }] });
    expect(res.usage.reportedCostUsd).toBeNull();
    expect(res.estimatedCostUsd).toBeCloseTo(0.0006, 6);
  });
});

const LUNA = 'openai/gpt-6-luna';
const HAIKU = 'anthropic/claude-haiku-5.5';
const SONNET = 'anthropic/claude-sonnet-5.5';
const GEMINI = 'google/gemini-3.8-flash';
const ask = [{ role: 'user' as const, content: 'x' }];
const bodyOf = (call: { body: unknown } | undefined) => call?.body as Record<string, unknown>;

describe('reasoning effort (thinking off)', () => {
  it('knows which models accept which value, and counts only the head of a list', () => {
    expect(acceptsReasoningEffort(LUNA, 'none')).toBe(true);
    expect(acceptsReasoningEffort(HAIKU, 'none')).toBe(true);
    // Mandatory thinkers in OpenRouter's catalog: they refuse `none`.
    expect(acceptsReasoningEffort(SONNET, 'none')).toBe(false);
    expect(acceptsReasoningEffort(GEMINI, 'none')).toBe(false);
    // A value nobody tried on the live API is not sent, even to a model that takes another one.
    expect(acceptsReasoningEffort(LUNA, 'low')).toBe(false);
    expect(modelsAccepting([LUNA, SONNET, GEMINI], 'none')).toBe(1);
    expect(modelsAccepting([LUNA, HAIKU, SONNET], 'none')).toBe(2);
    expect(modelsAccepting([SONNET, LUNA], 'none')).toBe(0);
    expect(modelsAccepting([], 'none')).toBe(0);
  });

  it('sends the value in a request that names only the models accepting it', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => chatResponse('ok', LUNA) }]);
    const res = await client.chatCompletions({ models: [LUNA, SONNET, GEMINI], messages: ask, reasoningEffort: 'none' });
    expect(calls).toHaveLength(1);
    expect(bodyOf(calls[0]).reasoning).toEqual({ effort: 'none' });
    // Sonnet and Gemini must think: OpenRouter would hand them the same body, so they are not in this request.
    expect(bodyOf(calls[0]).model).toBe(LUNA);
    expect(bodyOf(calls[0]).models).toBeUndefined();
    expect(res.reasoningEffort).toBe('none');
    expect(res.fallbackIndex).toBe(0);
  });

  it('keeps several leading models when each accepts the value', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => chatResponse('ok', HAIKU) }]);
    const res = await client.chatCompletions({ models: [LUNA, HAIKU, SONNET], messages: ask, reasoningEffort: 'none' });
    expect(bodyOf(calls[0]).models).toEqual([LUNA, HAIKU]);
    expect(bodyOf(calls[0]).reasoning).toEqual({ effort: 'none' });
    expect(res.fallbackIndex).toBe(1);
  });

  it('leaves the value out when the first model does not accept it: the request is the usual one', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => chatResponse('ok', SONNET) }]);
    const res = await client.chatCompletions({ models: [SONNET, LUNA], messages: ask, reasoningEffort: 'none' });
    expect(bodyOf(calls[0])).not.toHaveProperty('reasoning');
    expect(bodyOf(calls[0]).models).toEqual([SONNET, LUNA]);
    expect(res.reasoningEffort).toBeNull();
  });

  it('never sends it on a short check (that request has its own rule)', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => chatResponse('{}', LUNA) }]);
    await client.chatCompletions({ models: [LUNA], messages: ask, shortCheck: true, reasoningEffort: 'none' });
    expect(bodyOf(calls[0])).not.toHaveProperty('reasoning');
  });

  it('when the fast model is down, sends the usual request at once, so OpenRouter can answer from a fallback', async () => {
    let n = 0;
    const sleeps: number[] = [];
    const { client, calls } = makeClient([{ match: () => true, respond: () => ((n += 1) === 1 ? jsonResponse({ error: { message: 'overloaded', code: 503 } }, 503) : chatResponse('ok', SONNET)) }], { maxRetries: 1, sleep: async (ms) => void sleeps.push(ms) });
    const res = await client.chatCompletions({ models: [LUNA, SONNET, GEMINI], messages: ask, reasoningEffort: 'none' });
    expect(calls).toHaveLength(2);
    expect(bodyOf(calls[0]).model).toBe(LUNA);
    expect(bodyOf(calls[0]).reasoning).toEqual({ effort: 'none' });
    expect(bodyOf(calls[1]).models).toEqual([LUNA, SONNET, GEMINI]);
    expect(bodyOf(calls[1])).not.toHaveProperty('reasoning');
    // No waiting in between: the second request names other models.
    expect(sleeps).toEqual([]);
    expect(res.model).toBe(SONNET);
    expect(res.fallbackIndex).toBe(1);
    expect(res.reasoningEffort).toBeNull();
  });

  it('counts the usual request as the retry of the failed one: no more requests than before in an outage', async () => {
    let n = 0;
    const { client, calls } = makeClient([{ match: () => true, respond: () => ((n += 1) <= 2 ? jsonResponse({ error: { message: 'overloaded', code: 503 } }, 503) : chatResponse('ok', GEMINI)) }], { maxRetries: 1 });
    const res = await client.chatCompletions({ models: [LUNA, SONNET, GEMINI], messages: ask, reasoningEffort: 'none' });
    expect(calls.map((c) => bodyOf(c).models ?? bodyOf(c).model)).toEqual([LUNA, [LUNA, SONNET, GEMINI], [SONNET, GEMINI]]);
    expect(calls.map((c) => 'reasoning' in bodyOf(c))).toEqual([true, false, false]);
    expect(res.model).toBe(GEMINI);
    expect(res.fallbackIndex).toBe(2);
  });

  it('still sends the usual request when no retry is allowed (it is what would have been sent in the first place)', async () => {
    let n = 0;
    const { client, calls } = makeClient([{ match: () => true, respond: () => ((n += 1) === 1 ? jsonResponse({ error: { message: 'rate limited', code: 429 } }, 429) : chatResponse('ok', LUNA)) }], { maxRetries: 0 });
    const res = await client.chatCompletions({ models: [LUNA, SONNET, GEMINI], messages: ask, reasoningEffort: 'none' });
    expect(calls).toHaveLength(2);
    expect(bodyOf(calls[1]).models).toEqual([LUNA, SONNET, GEMINI]);
    expect(res.attempts).toBe(2);
  });

  it('when the value itself is refused, sends the usual request once: never less reliable than before', async () => {
    let n = 0;
    const warnings: Array<{ event: string; data?: Record<string, unknown> }> = [];
    const logger = { debug: () => {}, info: () => {}, warn: (event: string, data?: Record<string, unknown>) => void warnings.push({ event, data }), error: () => {} };
    const { client, calls } = makeClient([{ match: () => true, respond: () => ((n += 1) === 1 ? jsonResponse({ error: { message: 'Reasoning is mandatory for this endpoint and cannot be disabled.', code: 400 } }, 400) : chatResponse('ok', LUNA)) }], { logger });
    const res = await client.chatCompletions({ models: [LUNA, SONNET, GEMINI], messages: ask, reasoningEffort: 'none' });
    expect(calls).toHaveLength(2);
    expect(bodyOf(calls[0]).reasoning).toEqual({ effort: 'none' });
    expect(bodyOf(calls[1])).not.toHaveProperty('reasoning');
    expect(bodyOf(calls[1]).models).toEqual([LUNA, SONNET, GEMINI]);
    expect(res.reasoningEffort).toBeNull();
    expect(res.attempts).toBe(2);
    expect(warnings.map((w) => w.event)).toContain('openrouter.chat.reasoning_dropped');
    expect(warnings.find((w) => w.event === 'openrouter.chat.reasoning_dropped')?.data).toMatchObject({ effort: 'none', kind: 'bad_request', status: 400 });
  });

  it('does not send a second request after a refusal the usual request would meet as well', async () => {
    for (const [status, kind] of [[401, 'auth'], [402, 'insufficient_credits'], [413, 'payload_too_large']] as const) {
      const { client, calls } = makeClient([{ match: () => true, respond: () => jsonResponse({ error: { message: 'refused', code: status } }, status) }]);
      await expect(client.chatCompletions({ models: [LUNA, SONNET], messages: ask, reasoningEffort: 'none' })).rejects.toMatchObject({ kind });
      expect(calls).toHaveLength(1);
    }
  });

  it('drops an unknown first model as before and still sends the value to the next one that accepts it', async () => {
    let n = 0;
    const { client, calls } = makeClient([{ match: () => true, respond: () => ((n += 1) === 1 ? jsonResponse({ error: { message: 'openai/gpt-6-luna is not a valid model ID', code: 400 } }, 400) : chatResponse('ok', HAIKU)) }]);
    const res = await client.chatCompletions({ models: [LUNA, HAIKU, GEMINI], messages: ask, reasoningEffort: 'none' });
    expect(bodyOf(calls[0]).models).toEqual([LUNA, HAIKU]);
    expect(bodyOf(calls[1]).model).toBe(HAIKU);
    expect(bodyOf(calls[1]).reasoning).toEqual({ effort: 'none' });
    expect(res.fallbackIndex).toBe(1);
  });
});

describe('reading an answer while it is written (stream)', () => {
  const pieces = ['{"text":"Прив', 'ет! Как', ' дела?","transliteration":null', '}'];
  const whole = pieces.join('');

  it('asks for a stream, hands over the growing text, and returns the same result as a plain request', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => sseResponse(streamedChatEvents(pieces)) }]);
    const seen: string[] = [];
    const res = await client.chatCompletions({ models: [LUNA], messages: ask, reasoningEffort: 'none' }, { onContent: (soFar) => void seen.push(soFar) });
    expect(bodyOf(calls[0]).stream).toBe(true);
    expect(calls[0]?.headers.Accept).toBe('text/event-stream');
    expect(seen).toEqual([pieces[0], pieces[0]! + pieces[1]!, pieces[0]! + pieces[1]! + pieces[2]!, whole]);
    expect(res.content).toBe(whole);
    expect(res.finishReason).toBe('stop');
    expect(res.model).toBe(LUNA);
    expect(res.provider).toBe('TestProvider');
    expect(res.generationId).toBe('gen-stream');
    expect(res.usage).toMatchObject({ inputTokens: 100, outputTokens: 20, reportedCostUsd: 0.00005 });
    expect(res.estimatedCostUsd).toBe(0.00005);
    expect(res.firstContentMs).not.toBeNull();
    expect(res.reasoningEffort).toBe('none');
  });

  it('does not ask for a stream when nobody reads it', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => chatResponse('ok', LUNA) }]);
    const res = await client.chatCompletions({ models: [LUNA], messages: ask });
    expect(bodyOf(calls[0])).not.toHaveProperty('stream');
    expect(res.firstContentMs).toBeNull();
  });

  it('rebuilds the text whatever the network chunks are (a cut inside a line, inside a Cyrillic letter)', async () => {
    const body = streamedChatEvents(pieces);
    const bytes = new TextEncoder().encode(body);
    // Every third byte: most cuts fall inside an event, many inside a two-byte Cyrillic letter.
    const cuts = Array.from({ length: Math.floor(bytes.length / 3) }, (_, i) => (i + 1) * 3);
    const { client } = makeClient([{ match: () => true, respond: () => sseResponse(body, cuts) }]);
    const seen: string[] = [];
    const res = await client.chatCompletions({ models: [LUNA], messages: ask }, { onContent: (soFar) => void seen.push(soFar) });
    expect(res.content).toBe(whole);
    expect(seen.at(-1)).toBe(whole);
    expect(seen.every((text) => whole.startsWith(text))).toBe(true);
    expect(JSON.parse(res.content)).toEqual({ text: 'Привет! Как дела?', transliteration: null });
  });

  it('reads a stream that ends without a last line break or a [DONE] line', async () => {
    const body = streamedChatEvents(pieces).replace(/\ndata: \[DONE\]\n$/, '').trimEnd();
    const { client } = makeClient([{ match: () => true, respond: () => sseResponse(body) }]);
    const res = await client.chatCompletions({ models: [LUNA], messages: ask }, { onContent: () => {} });
    expect(res.content).toBe(whole);
    expect(res.finishReason).toBe('stop');
  });

  it('reads an upstream that answers whole all the same: the text is handed over once', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => chatResponse(whole, LUNA) }]);
    const seen: string[] = [];
    const res = await client.chatCompletions({ models: [LUNA], messages: ask }, { onContent: (soFar) => void seen.push(soFar) });
    expect(bodyOf(calls[0]).stream).toBe(true);
    expect(seen).toEqual([whole]);
    expect(res.content).toBe(whole);
    expect(res.usage).toMatchObject({ inputTokens: 100, outputTokens: 20 });
    // A whole body that carries an error is the error it would be without a stream.
    const refused = makeClient([{ match: () => true, respond: () => jsonResponse({ error: { message: 'Provider returned error', code: 429 } }) }], { maxRetries: 0 });
    await expect(refused.client.chatCompletions({ models: [LUNA], messages: ask }, { onContent: () => {} })).rejects.toMatchObject({ kind: 'rate_limited' });
  });

  it('treats a provider failing midway like any failed request: classified, retried from the start', async () => {
    let n = 0;
    const broken = `${streamedChatEvents(pieces.slice(0, 2), LUNA, { finishReason: null })}\ndata: ${JSON.stringify({ id: 'gen-stream', error: { code: 502, message: 'Provider disconnected' }, choices: [{ delta: { content: '' }, finish_reason: 'error' }] })}\n\n`;
    const { client, calls } = makeClient([{ match: () => true, respond: () => sseResponse((n += 1) === 1 ? broken : streamedChatEvents(pieces)) }], { maxRetries: 1 });
    const seen: string[] = [];
    const res = await client.chatCompletions({ models: [LUNA], messages: ask }, { onContent: (soFar) => void seen.push(soFar) });
    expect(calls).toHaveLength(2);
    expect(res.content).toBe(whole);
    expect(res.attempts).toBe(2);
    // The second request starts again from a shorter text.
    expect(seen.slice(0, 3)).toEqual([pieces[0], pieces[0]! + pieces[1]!, pieces[0]]);
  });

  it('does not take a cut stream for an answer', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => sseResponse(streamedChatEvents(pieces.slice(0, 2), LUNA, { finishReason: null })) }], { maxRetries: 0 });
    await expect(client.chatCompletions({ models: [LUNA], messages: ask }, { onContent: () => {} })).rejects.toMatchObject({ kind: 'network', retryable: true });
    expect(calls).toHaveLength(1);
  });

  it('classifies a refusal that comes before the stream starts (no credit left)', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => jsonResponse({ error: { message: 'This request requires more credits', code: 402 } }, 402) }]);
    await expect(client.chatCompletions({ models: [LUNA, SONNET], messages: ask, reasoningEffort: 'none' }, { onContent: () => {} })).rejects.toMatchObject({ kind: 'insufficient_credits', status: 402 });
    expect(calls).toHaveLength(1);
  });

  it('falls back to the usual request, still as a stream, when the value is refused', async () => {
    let n = 0;
    const { client, calls } = makeClient([{ match: () => true, respond: () => ((n += 1) === 1 ? jsonResponse({ error: { message: 'unsupported parameter: reasoning', code: 400 } }, 400) : sseResponse(streamedChatEvents(pieces, SONNET))) }]);
    const res = await client.chatCompletions({ models: [LUNA, SONNET], messages: ask, reasoningEffort: 'none' }, { onContent: () => {} });
    expect(bodyOf(calls[1])).not.toHaveProperty('reasoning');
    expect(bodyOf(calls[1]).stream).toBe(true);
    expect(bodyOf(calls[1]).models).toEqual([LUNA, SONNET]);
    expect(res.model).toBe(SONNET);
    expect(res.fallbackIndex).toBe(1);
  });

  it('keeps the answer when the listener fails (the request is not paid twice)', async () => {
    const { client, calls } = makeClient([{ match: () => true, respond: () => sseResponse(streamedChatEvents(pieces)) }]);
    const res = await client.chatCompletions({ models: [LUNA], messages: ask }, { onContent: () => { throw new Error('listener broke'); } });
    expect(calls).toHaveLength(1);
    expect(res.content).toBe(whole);
  });

  it('keeps the deadline while the body is read: a stream that stalls is a timeout', async () => {
    let requests = 0;
    const client = new OpenRouterClient({
      apiKey: 'k', sleep: noSleep, maxRetries: 0, fetch: async (_url, init) => {
        requests += 1;
        return new Response(new ReadableStream({
          start(controller) {
            controller.enqueue(new TextEncoder().encode(streamedChatEvents(pieces.slice(0, 1), LUNA, { finishReason: null })));
            init?.signal?.addEventListener('abort', () => controller.error(new Error('interrupted')));
          },
        }), { headers: { 'content-type': 'text/event-stream' } });
      },
    });
    const seen: string[] = [];
    await expect(client.chatCompletions({ models: [LUNA], messages: ask }, { timeoutMs: 20, onContent: (soFar) => void seen.push(soFar) })).rejects.toMatchObject({ kind: 'timeout' });
    expect(seen).toEqual([pieces[0]]);
    expect(requests).toBe(1);
  });
});

describe('OpenRouterClient.audio', () => {
  it('transcriptions: JSON base64 transport sends input_audio and maps verbose_json', async () => {
    const { client, calls } = makeClient([
      {
        match: (u) => u.endsWith('/audio/transcriptions'),
        respond: () => jsonResponse({ text: ' Bonjour ', language: 'fr', duration: 2.5, usage: { seconds: 2.52, cost: 0.0000189 }, segments: [{ id: 0, start: 0.18, end: 2.52, text: ' Bonjour', avg_logprob: -0.08 }], words: [{ word: ' Bonjour', start: 0.18, end: 0.88 }] }),
      },
    ]);
    const res = await client.audio.transcriptions({ model: 'openai/whisper-large-v3', audio: { base64: 'AAAA', format: 'wav' }, language: 'fr', responseFormat: 'verbose_json', timestampGranularities: ['segment', 'word'] });
    const body = calls[0]?.body as Record<string, unknown>;
    expect(body.input_audio).toEqual({ data: 'AAAA', format: 'wav' });
    expect(body.language).toBe('fr');
    expect(body.timestamp_granularities).toEqual(['segment', 'word']);
    expect(res.text).toBe('Bonjour');
    expect(res.segments[0]).toMatchObject({ text: 'Bonjour', avgLogprob: -0.08 });
    expect(res.words[0]?.word).toBe('Bonjour');
    expect(res.usage.seconds).toBe(2.52);
    expect(res.estimatedCostUsd).toBe(0.0000189);
  });

  it('transcriptions: keeps Whisper segment compression_ratio and temperature for the non-speech gate (null when absent or not finite)', async () => {
    const segments = [
      { id: 0, seek: 0, start: 0, end: 4, text: ' Thank you. Thank you. Thank you. Thank you.', tokens: [50364, 1044], temperature: 0.4, avg_logprob: -0.31, compression_ratio: 4.6, no_speech_prob: 0.12 },
      { id: 1, start: 4, end: 5, text: ' Bonjour', avg_logprob: -0.1, no_speech_prob: 0.02 },
      { id: 2, start: 5, end: 6, text: ' madame', avg_logprob: -0.2, compression_ratio: 'NaN', temperature: null },
    ];
    const { client } = makeClient([{ match: (u) => u.endsWith('/audio/transcriptions'), respond: () => jsonResponse({ text: 'Thank you. Thank you. Thank you. Thank you. Bonjour madame', language: 'en', duration: 6, segments }) }]);
    const res = await client.audio.transcriptions({ model: 'openai/whisper-large-v3', audio: { base64: 'AAAA', format: 'wav' }, responseFormat: 'verbose_json', timestampGranularities: ['segment'] });
    expect(res.segments[0]).toMatchObject({ compressionRatio: 4.6, temperature: 0.4, avgLogprob: -0.31, noSpeechProb: 0.12 });
    expect(res.segments[1]).toMatchObject({ compressionRatio: null, temperature: null });
    expect(res.segments[2]).toMatchObject({ compressionRatio: null, temperature: null });
  });

  it('transcriptions: multipart transport sends a file field', async () => {
    const { client, calls } = makeClient([{ match: (u) => u.endsWith('/audio/transcriptions'), respond: () => jsonResponse({ text: 'hola', usage: { seconds: 1 } }) }]);
    const res = await client.audio.transcriptions({ model: 'google/gemini-3.5-transcribe', audio: { bytes: new Uint8Array([1, 2, 3]), format: 'wav' }, language: 'es' });
    expect(calls[0]?.rawBody).toBeInstanceOf(FormData);
    expect(calls[0]?.body).toMatchObject({ model: 'google/gemini-3.5-transcribe', language: 'es' });
    expect(String((calls[0]?.body as Record<string, unknown>).file)).toContain('blob 3');
    expect(res.text).toBe('hola');
    expect(res.estimatedCostUsd).toBeNull(); // token-priced model, no token usage reported
  });

  it('speech: returns raw bytes, mime type and parsed pcm rate; sends voice/instructions', async () => {
    const { client, calls } = makeClient([{ match: (u) => u.endsWith('/audio/speech'), respond: () => new Response(new Uint8Array(4800), { status: 200, headers: { 'content-type': 'audio/pcm;rate=24000;channels=1', 'x-generation-id': 'gen-tts-1' } }) }]);
    const res = await client.audio.speech({ model: 'google/gemini-3.8-flash-lite-tts', input: 'Bonjour', voice: 'Kore', responseFormat: 'pcm', instructions: 'slow' });
    expect(calls[0]?.body).toEqual({ model: 'google/gemini-3.8-flash-lite-tts', input: 'Bonjour', voice: 'Kore', response_format: 'pcm', instructions: 'slow' });
    expect(res.bytes.byteLength).toBe(4800);
    expect(res.mimeType).toBe('audio/pcm');
    expect(res.sampleRateHz).toBe(24000);
    expect(res.generationId).toBe('gen-tts-1');
    expect(res.estimatedCostUsd).toBeCloseTo(7 * 0.0000005, 10);
  });

  it('speech: surfaces provider validation errors (e.g. Gemini only supports pcm)', async () => {
    const { client } = makeClient([{ match: () => true, respond: () => jsonResponse({ error: { message: 'Gemini TTS only supports response_format="pcm". Got "mp3".', code: 400 } }, 400) }]);
    await expect(client.audio.speech({ model: 'google/gemini-3.8-flash-lite-tts', input: 'x', voice: 'Kore', responseFormat: 'mp3' })).rejects.toMatchObject({ kind: 'bad_request', status: 400 });
  });

  // The lighter voice sends its sound while it is made: the answer is OK long before the clip is whole.
  const PCM = { 'content-type': 'audio/pcm;rate=24000;channels=1' };
  const ASK = { model: 'google/gemini-3.8-flash-lite-tts', input: 'Bonjour', voice: 'Kore', responseFormat: 'pcm' } as const;
  /** An OK answer that sends 0.05 s of sound, then does what `then` says when more is asked of it. */
  const started = (then: (controller: ReadableStreamDefaultController<Uint8Array>) => void, signal?: AbortSignal | null) =>
    new Response(new ReadableStream<Uint8Array>({
      start(controller) {
        controller.enqueue(new Uint8Array(2400));
        signal?.addEventListener('abort', () => controller.error(new Error('interrupted')));
      },
      pull: then,
    }), { headers: PCM });

  it('speech: keeps the time limit while the sound arrives: a clip that stalls midway is a timeout', async () => {
    let requests = 0;
    const client = new OpenRouterClient({ apiKey: 'k', sleep: noSleep, maxRetries: 0, fetch: async (_url, init) => {
      requests += 1;
      return started(() => {}, init?.signal);
    } });
    await expect(client.audio.speech(ASK, { timeoutMs: 20 })).rejects.toMatchObject({ kind: 'timeout' });
    expect(requests).toBe(1);
  });

  it('speech: a clip that breaks midway is a failed request, not a short clip: asked again from the start', async () => {
    let requests = 0;
    const client = new OpenRouterClient({ apiKey: 'k', sleep: noSleep, random: () => 0, maxRetries: 1, fetch: async () => {
      requests += 1;
      return requests === 1 ? started((controller) => controller.error(new Error('connection reset'))) : new Response(new Uint8Array(4800), { headers: PCM });
    } });
    const res = await client.audio.speech(ASK);
    expect(res.bytes.byteLength).toBe(4800);
    expect(requests).toBe(2);
  });

  it('speech: a clip that breaks midway and may not be asked again is a network failure', async () => {
    let requests = 0;
    const client = new OpenRouterClient({ apiKey: 'k', sleep: noSleep, fetch: async () => {
      requests += 1;
      return started((controller) => controller.error(new Error('connection reset')));
    } });
    await expect(client.audio.speech(ASK, { maxRetries: 0 })).rejects.toMatchObject({ kind: 'network' });
    expect(requests).toBe(1);
  });

  it("speech: the caller's signal stops a clip that is still arriving", async () => {
    const caller = new AbortController();
    const client = new OpenRouterClient({ apiKey: 'k', sleep: noSleep, maxRetries: 0, fetch: async (_url, init) => {
      queueMicrotask(() => caller.abort(new Error('the caller left')));
      return started(() => {}, init?.signal);
    } });
    await expect(client.audio.speech(ASK, { signal: caller.signal, timeoutMs: 5_000 })).rejects.toMatchObject({ kind: 'network' });
  });

  it('speech: a refusal is still classified by its status and message, with the time limit over its body too', async () => {
    const { client } = makeClient([{ match: () => true, respond: () => jsonResponse({ error: { message: 'No endpoints found for google/gemini-3.8-flash-lite-tts.', code: 404 } }, 404) }]);
    await expect(client.audio.speech(ASK)).rejects.toMatchObject({ kind: 'invalid_model', status: 404 });
  });
});

describe('models + pricing', () => {
  it('lists models and refreshes pricing from the catalog', async () => {
    const { client } = makeClient([{ match: (u) => u.includes('/models'), respond: () => jsonResponse({ data: [{ id: 'x/tts', name: 'X', pricing: { prompt: '0.00001', completion: '0' }, architecture: { input_modalities: ['text'], output_modalities: ['speech'] }, supported_voices: ['a', 'b'] }] }) }]);
    const list = await client.models.list({ outputModality: 'speech' });
    expect(list[0]).toMatchObject({ id: 'x/tts', supportedVoices: ['a', 'b'], outputModalities: ['speech'] });
    expect(await client.models.refreshPricing()).toBe(3); // text + speech + transcription catalogs
    expect(client.pricing.get('x/tts')).toMatchObject({ unit: 'character', promptUsd: 0.00001, source: 'live-models-endpoint' });
  });

  it('PricingTable estimates per unit type', () => {
    const p = new PricingTable();
    expect(p.estimateChat('anthropic/claude-haiku-5.5', 1_000_000, 0)).toBeCloseTo(0.1, 6);
    expect(p.estimateSpeech('hexgrad/kokoro-82m', 1000)).toBeCloseTo(0.00062, 8);
    expect(p.estimateTranscription('openai/whisper-large-v3', 60, null, null)).toBeCloseTo(0.00045, 8);
    expect(p.estimateTranscription('google/gemini-3.5-transcribe', 60, 64, 9)).toBeCloseTo(64 * 0.000002 + 9 * 0.000012, 10);
    expect(p.estimateChat('unknown/model', 1, 1)).toBeNull();
  });
});

describe('redaction + classification', () => {
  it('never logs learner text', () => {
    const r = redactChatRequest({ models: ['m'], messages: [{ role: 'user', content: 'my secret phone 0612345678' }] });
    expect(JSON.stringify(r)).not.toContain('0612345678');
    expect(r.messages[0]).toMatchObject({ role: 'user', chars: 26 });
    expect(r.messages[0]?.fingerprint).toHaveLength(16);
  });
  it('scrubs keys from error messages', () => {
    expect(redactErrorMessage('bad key sk-or-v1-abcdef Bearer xyz')).toBe('bad key sk-or-[redacted] Bearer [redacted]');
  });
  it('classifies invalid-model and endpoint-mismatch messages', () => {
    expect(classifyError(400, { error: { message: 'foo/bar is not a valid model ID' } }, 'r')).toMatchObject({ kind: 'invalid_model', modelId: 'foo/bar' });
    expect(classifyError(400, { error: { message: 'openai/whisper-large-v3 is a transcription model and cannot be used with the chat/completions endpoint.' } }, 'r')).toMatchObject({ kind: 'invalid_model', modelId: 'openai/whisper-large-v3' });
    expect(classifyError(402, { error: { message: 'credits' } }, 'r').kind).toBe('insufficient_credits');
    expect(new OpenRouterError('rate_limited', 'x', { requestId: 'r' }).retryable).toBe(true);
  });
});

describe('util', () => {
  it('base64 round-trips and hashes deterministically', async () => {
    const bytes = new Uint8Array([0, 1, 2, 250, 255]);
    expect(base64ToBytes(bytesToBase64(bytes))).toEqual(bytes);
    expect(fnv1a64Hex('abc')).toBe(fnv1a64Hex('abc'));
    expect(await sha256Hex('abc')).toBe('ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  });
  it('wraps pcm into wav and computes durations', () => {
    const pcm = new Uint8Array(32_000);
    const wav = pcm16ToWav(pcm, 16_000);
    expect(wav.byteLength).toBe(32_044);
    expect(String.fromCharCode(...wav.subarray(0, 4))).toBe('RIFF');
    expect(pcm16DurationMs(32_000, 16_000)).toBe(1000);
  });
  it('parses MP3 frame headers for duration', () => {
    // Build 38 MPEG1 Layer III frames @128kbps/44.1kHz (417 bytes each, no padding) ≈ 992 ms.
    const frames = 38;
    const bytes = new Uint8Array(417 * frames);
    for (let i = 0; i < frames; i += 1) bytes.set([0xff, 0xfb, 0x90, 0x00], i * 417);
    expect(mp3DurationMs(bytes)).toBe(Math.round(((1152 * frames) / 44100) * 1000));
    expect(mp3DurationMs(new Uint8Array(10))).toBeNull();
  });
  it('redacts PII', () => {
    expect(redactPii('mail me at a.b@example.com or +33 6 12 34 56 78, see https://x.y/z')).toBe('mail me at [email] or [number], see [url]');
  });
});
