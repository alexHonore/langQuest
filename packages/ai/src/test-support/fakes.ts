/** Shared test doubles (no network). */
import type { z } from 'zod';
import { buildLanguageContext, type AiTaskName, type ConversationContext, type LanguageContext, type Prompt, type TextReasoner, type TextReasonerOptions, type CourseTrackId } from '@langquest/contracts';
import type { CharacterPersona } from '../prompts/builders';

export const ENROLLMENT_ID = '11111111-1111-4111-8111-111111111111';
export const CHARACTER_ID = '22222222-2222-4222-8222-222222222222';
export const SESSION_ID = '33333333-3333-4333-8333-333333333333';

export const ctxFor = (track: CourseTrackId, source: LanguageContext['sourceLanguage'] = 'fr', level: LanguageContext['learnerLevel'] = 'beginner'): LanguageContext =>
  buildLanguageContext({ uiLocale: 'fr-CA', enrollmentId: ENROLLMENT_ID, sourceLanguageCode: source, courseTrackId: track, learnerLevel: level });

export const conversationContext = (track: CourseTrackId, source: LanguageContext['sourceLanguage'] = 'fr'): ConversationContext => ({
  language: ctxFor(track, source),
  missionId: null,
  characterId: CHARACTER_ID,
  scenarioId: null,
  sceneFacts: ['A small café near the station', 'It is morning'],
  objectives: [
    { id: 'greet', description: 'Greet the barista', skillKeys: ['greetings.basic'], completed: false },
    { id: 'order_coffee', description: 'Order a coffee', skillKeys: ['ordering.cafe'], completed: false },
  ],
  recentWeaknessSkillKeys: ['numbers.prices'],
  turnSummary: '',
  register: 'casual',
  relationshipSummary: null,
});

export const persona: CharacterPersona = { id: CHARACTER_ID, name: 'Samira', role: 'a barista', region: 'Casablanca', personality: 'warm, playful, patient', voiceId: 'ary-f-1', speechSpeed: 'normal' };

type Handler = (prompt: Prompt, locale: LanguageContext) => unknown;

/** Scripted TextReasoner: responses queued per task; the Zod schema validates each reply like the real one. */
export class FakeReasoner implements TextReasoner {
  readonly calls: Array<{ task: AiTaskName; prompt: Prompt; locale: LanguageContext; options?: TextReasonerOptions }> = [];
  private readonly queues = new Map<AiTaskName, Handler[]>();

  on(task: AiTaskName, handler: Handler | unknown): this {
    const list = this.queues.get(task) ?? [];
    list.push(typeof handler === 'function' ? (handler as Handler) : () => handler);
    this.queues.set(task, list);
    return this;
  }

  async generateStructured<T>(task: AiTaskName, locale: LanguageContext, prompt: Prompt, schema: z.ZodType<T>, options?: TextReasonerOptions): Promise<T> {
    this.calls.push({ task, prompt, locale, options });
    const list = this.queues.get(task) ?? [];
    const handler = list.length > 1 ? list.shift() : list[0];
    if (!handler) throw new Error(`FakeReasoner: no response scripted for task ${task}`);
    const reply = handler(prompt, locale);
    // A caller that reads the answer while it is written gets it in pieces, as a model would send it, with a pause
    // after each piece (so work started on a piece can run before the next one arrives).
    if (options?.onPartialText) {
      // An answer whose first request was cut is written again from its start: the reader sees the cut one first.
      const cut = this.cutFirst;
      this.cutFirst = null;
      const answers = cut === null ? [JSON.stringify(reply)] : [JSON.stringify(cut).slice(0, -2), JSON.stringify(reply)];
      for (const written of answers) {
        const step = Math.max(1, Math.ceil(written.length / this.pieces));
        for (let end = step; end < written.length + step; end += step) {
          options.onPartialText(written.slice(0, end));
          await this.pause();
        }
      }
    }
    return schema.parse(reply);
  }

  /** In how many pieces a reply is written for a caller that reads it as it is written. */
  pieces = 8;
  /**
   * The next answer read while it is written is written twice: this one first, cut just before its end (as when the
   * connection to the model drops and the client asks again by itself), then the scripted one. Used once.
   */
  cutFirst: unknown = null;
  /** What happens between two pieces (tests replace it to let other work finish first). */
  pause: () => Promise<void> = () => Promise.resolve();
}

/** Minimal fetch mock that routes by URL substring and records every call. */
export interface RecordedCall {
  url: string;
  method: string;
  headers: Record<string, string>;
  body: unknown;
  rawBody: BodyInit | null | undefined;
}

export function mockFetch(routes: Array<{ match: (url: string, body: unknown) => boolean; respond: (call: RecordedCall, n: number) => Response | Promise<Response> }>) {
  const calls: RecordedCall[] = [];
  const fetchImpl = (async (input: RequestInfo | URL, init?: RequestInit): Promise<Response> => {
    const url = typeof input === 'string' ? input : input instanceof URL ? input.toString() : input.url;
    const rawBody = init?.body;
    let body: unknown = null;
    if (typeof rawBody === 'string') {
      try {
        body = JSON.parse(rawBody);
      } catch {
        body = rawBody;
      }
    } else if (rawBody instanceof FormData) {
      body = Object.fromEntries([...rawBody.entries()].map(([k, v]) => [k, v instanceof Blob ? `<blob ${v.size} ${v.type}>` : v]));
    }
    const call: RecordedCall = { url, method: init?.method ?? 'GET', headers: (init?.headers as Record<string, string>) ?? {}, body, rawBody };
    calls.push(call);
    const route = routes.find((r) => r.match(url, body));
    if (!route) return new Response(JSON.stringify({ error: { message: `no route for ${url}`, code: 404 } }), { status: 404, headers: { 'content-type': 'application/json' } });
    return route.respond(call, calls.length);
  }) as typeof fetch;
  return { fetchImpl, calls };
}

export const jsonResponse = (data: unknown, status = 200, headers: Record<string, string> = {}): Response =>
  new Response(JSON.stringify(data), { status, headers: { 'content-type': 'application/json', ...headers } });

export const chatResponse = (content: string, model = 'anthropic/claude-haiku-5.5', extra: Record<string, unknown> = {}) =>
  jsonResponse({ id: 'gen-test', model, provider: 'TestProvider', choices: [{ message: { role: 'assistant', content }, finish_reason: 'stop' }], usage: { prompt_tokens: 100, completion_tokens: 20, cost: 0.00005 }, ...extra });

/**
 * A streamed chat completion as OpenRouter sends it (`stream: true`): a comment line while the model starts, one
 * event per piece of text, a last event with why it stopped and the usage, then `[DONE]`. `cuts` are the byte
 * offsets where the body is split into network chunks (a chunk may end inside a line, or inside a character).
 */
export const streamedChatEvents = (pieces: readonly string[], model = 'openai/gpt-6-luna', extra: { finishReason?: string | null; usage?: Record<string, unknown> | null } = {}): string => {
  const head = { id: 'gen-stream', model, provider: 'TestProvider', object: 'chat.completion.chunk' };
  const lines = [': OPENROUTER PROCESSING', ''];
  for (const piece of pieces) lines.push(`data: ${JSON.stringify({ ...head, choices: [{ index: 0, delta: { role: 'assistant', content: piece }, finish_reason: null }] })}`, '');
  const finishReason = extra.finishReason === undefined ? 'stop' : extra.finishReason;
  if (finishReason !== null) {
    const usage = extra.usage === undefined ? { prompt_tokens: 100, completion_tokens: 20, cost: 0.00005 } : extra.usage;
    lines.push(`data: ${JSON.stringify({ ...head, choices: [{ index: 0, delta: { content: '' }, finish_reason: finishReason }], ...(usage ? { usage } : {}) })}`, '');
    lines.push('data: [DONE]', '');
  }
  return lines.join('\n');
};

export const sseResponse = (body: string, cuts: readonly number[] = [], status = 200): Response => {
  const bytes = new TextEncoder().encode(body);
  const edges = [0, ...cuts.filter((c) => c > 0 && c < bytes.length), bytes.length];
  const stream = new ReadableStream<Uint8Array>({
    start(controller) {
      for (let i = 0; i + 1 < edges.length; i += 1) controller.enqueue(bytes.slice(edges[i], edges[i + 1]));
      controller.close();
    },
  });
  return new Response(stream, { status, headers: { 'content-type': 'text/event-stream' } });
};

/** A tiny valid MP3 frame sequence is not worth synthesising; use PCM for audio fixtures. */
export const pcmFixture = (ms: number, rate = 16_000): Uint8Array => new Uint8Array(Math.round((ms / 1000) * rate * 2));
