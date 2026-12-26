/**
 * A turn answered text first (`stream: true` on `POST /v1/ai/conversation/:id/turn`). Through the REAL app, the real
 * `@langquest/ai` pipeline, character agent and language guard, and the offline fakes of `route-fixtures` (nothing
 * leaves the process; the stand-in for OpenRouter writes its answer in pieces when asked for a stream, as OpenRouter
 * does):
 *
 * - the reply comes as events: the line as soon as it is written and checked, then the whole turn as it was recorded,
 *   then its voice, then the end; the turn is recorded and sent while the voice is still being made;
 * - a voice that fails leaves the text standing (the JSON answer loses the whole turn in that case);
 * - `voice: false` makes no voice, in either kind of answer;
 * - whatever is settled without the character is still one JSON body in the usual envelope;
 * - a failure after the stream began is an `error` event with the code and status the envelope would have had;
 * - nothing reopens a finished session, and a reply another request recorded first is the one sent.
 * - a client that leaves in the middle (its request is stopped, as at Cloudflare) leaves nothing half done: before
 *   the reply is written nothing is recorded and the same turn can be asked again; after, the reply stays recorded.
 * - a reply that is not kept (another request answered the turn) stops the voice request still in flight; the rule
 *   for the stream's time limit itself is tested with `streamBudget` in `middleware.test.ts`.
 * - without the flag the answer is the JSON body it always was, voice included.
 */
import { bytesToBase64, pcm16ToWav } from '@langquest/ai/util';
import { CONVERSATION_TURN_STREAM_CONTENT_TYPE, ConversationTurnResponseSchema, ConversationTurnStreamEventSchema, apiEnvelope, type ConversationTurnStreamEvent } from '@langquest/contracts';
import { afterEach, describe, expect, it } from 'vitest';
import { enrollmentRow, profileRow, routeHarness, type DbRow, type RouteHarness, type ScriptedResponse } from './route-fixtures';

const LEARNER = '11111111-1111-4111-8111-111111111111';
const CHARACTER_ID = '44444444-4444-4444-8444-444444444444';
const NOW = () => new Date().toISOString();
const TurnEnvelope = apiEnvelope(ConversationTurnResponseSchema);

const LINE = 'Bonjour ! Un café, bien sûr. Sur place ou à emporter ?';
const reply = (over: DbRow = {}) => JSON.stringify({ text: LINE, transliteration: null, sourceGloss: 'Hello! A coffee, of course. For here or to go?', expression: 'talking', respondsToCommand: null, tentativeObjectiveIds: [], endsConversation: false, ...over });

/** A short spoken take: a 440 Hz tone, loud enough for the server's own level check. */
const TONE_WAV = bytesToBase64(pcm16ToWav(new Uint8Array(Int16Array.from({ length: 14_400 }, (_, i) => Math.round(8_000 * Math.sin((2 * Math.PI * 440 * i) / 16_000))).buffer), 16_000));
const clip = { base64: TONE_WAV, mime: 'audio/wav', durationMs: 900 };

const characterRow = (): DbRow => ({ id: CHARACTER_ID, character_key: 'fr-cafe-camille', name: 'Camille', role: 'barista', home_region: 'Paris', personality: 'warm and patient', target_variety_id: 'fr', regional_option: null, relationships: {}, safety_rules: [], state: 'published', storyline_facts: ['A small café near the station'], voice_profile: {}, portrait_visual_asset_id: null, created_at: NOW(), updated_at: NOW() });
const sessionRow = (enrollmentId: string, over: DbRow = {}): DbRow => ({ id: crypto.randomUUID(), user_id: LEARNER, enrollment_id: enrollmentId, mission_id: null, scenario_id: null, character_id: CHARACTER_ID, target_variety_id: 'fr', source_language_code: 'en', mode: 'text_only', state: 'listening', pipeline: 'text_only', speech_retention: 'none', scope: { kind: 'free' }, started_at: NOW(), updated_at: NOW(), created_at: NOW(), ended_at: null, turn_count: 0, last_seq: 0, objectives_completed: [], summary: null, revision: 0, rubric_outcomes: null, ...over });
const VOICE = { mode: 'push_to_talk', pipeline: 'stt_llm_tts' };

interface Fixture {
  h: RouteHarness;
  token: string;
  french: DbRow;
}

async function setup(): Promise<Fixture> {
  const h = routeHarness({ openRouter: true });
  h.db.seed('profiles', [profileRow(LEARNER)]);
  const [french] = h.db.seed('user_course_enrollments', [enrollmentRow(LEARNER, 'french', { source_language_code: 'en' })]);
  h.db.seed('characters', [characterRow()]);
  h.openrouter.chat = () => reply();
  return { h, token: await h.token(LEARNER), french: french! };
}

const seedSession = (f: Fixture, over: DbRow = {}): string => f.h.db.seed('conversation_sessions', [sessionRow(f.french.id as string, over)])[0]!.id as string;
const typed = (text: string, over: DbRow = {}) => ({ clientTurnId: crypto.randomUUID(), input: { kind: 'text', text }, clientState: { state: 'listening', lastSeq: 0, lastCharacterTurnId: null }, bargeIn: false, ...over });
const spoken = (over: DbRow = {}) => ({ clientTurnId: crypto.randomUUID(), input: { kind: 'audio', assetId: crypto.randomUUID(), durationMs: 900, transcriptHint: null }, audio: clip, clientState: { state: 'listening', lastSeq: 0, lastCharacterTurnId: null }, bargeIn: false, ...over });
const turnsOf = (f: Fixture, speaker: 'learner' | 'character') => f.h.db.rows('conversation_turns').filter((t) => t.speaker === speaker);
const sessionOf = (f: Fixture, id: string) => f.h.db.rows('conversation_sessions').find((s) => s.id === id)!;

const gate = () => {
  let open!: () => void;
  const opened = new Promise<void>((resolve) => (open = resolve));
  return { open, opened };
};

interface Answer {
  status: number;
  contentType: string;
  /** The next event of a streamed answer; null at its end. Every event is checked against the contract. */
  next(): Promise<ConversationTurnStreamEvent | null>;
  rest(): Promise<ConversationTurnStreamEvent[]>;
  /** The body of an answer that is not a stream. */
  json(): Promise<unknown>;
  /** The client goes away: its request is stopped (the platform tells the Worker so) and nobody reads any more. */
  leave(): Promise<void>;
}

/** Sends a turn and reads the answer as it arrives, like a client that asked for the stream. */
async function send(f: Fixture, sessionId: string, body: DbRow): Promise<Answer> {
  const client = new AbortController();
  const res = await f.h.ctx.app.request(`/v1/ai/conversation/${sessionId}/turn`, { method: 'POST', headers: { authorization: `Bearer ${f.token}`, 'content-type': 'application/json' }, body: JSON.stringify(body), signal: client.signal });
  const reader = res.body!.getReader();
  const decoder = new TextDecoder();
  let buffer = '';
  const next = async (): Promise<ConversationTurnStreamEvent | null> => {
    for (;;) {
      const cut = buffer.indexOf('\n\n');
      if (cut >= 0) {
        const block = buffer.slice(0, cut);
        buffer = buffer.slice(cut + 2);
        const event = /^event: (.+)$/m.exec(block)?.[1];
        const data = /^data: (.+)$/m.exec(block)?.[1];
        return ConversationTurnStreamEventSchema.parse({ event, data: JSON.parse(data ?? 'null') });
      }
      const { done, value } = await reader.read();
      if (done) return null;
      buffer += decoder.decode(value, { stream: true });
    }
  };
  const rest = async () => {
    const events: ConversationTurnStreamEvent[] = [];
    for (let e = await next(); e; e = await next()) events.push(e);
    return events;
  };
  const json = async () => {
    let text = buffer;
    for (let r = await reader.read(); !r.done; r = await reader.read()) text += decoder.decode(r.value, { stream: true });
    return JSON.parse(text) as unknown;
  };
  const leave = async () => {
    client.abort();
    await reader.cancel().catch(() => {});
  };
  return { status: res.status, contentType: res.headers.get('content-type') ?? '', next, rest, json, leave };
}
const stream = (f: Fixture, sessionId: string, body: DbRow) => send(f, sessionId, { ...body, stream: true });
const names = (events: ConversationTurnStreamEvent[]) => events.map((e) => e.event);
const dataOf = <E extends ConversationTurnStreamEvent['event']>(events: ConversationTurnStreamEvent[], event: E) => events.find((e): e is Extract<ConversationTurnStreamEvent, { event: E }> => e.event === event)!.data;

describe('a turn answered text first (stream)', () => {
  let f: Fixture;
  afterEach(() => f.h.restore());

  it('a typed turn: the line, then the whole turn as recorded, then the end; the model was read while it wrote', async () => {
    f = await setup();
    const sessionId = seedSession(f);
    const answer = await stream(f, sessionId, typed('Bonjour, un café s’il vous plaît'));
    expect(answer.status).toBe(200);
    expect(answer.contentType).toContain(CONVERSATION_TURN_STREAM_CONTENT_TYPE);
    const events = await answer.rest();
    expect(names(events)).toEqual(['line', 'turn', 'done']);
    expect(dataOf(events, 'line')).toEqual({ text: LINE });
    const turn = dataOf(events, 'turn');
    const character = turnsOf(f, 'character');
    expect(character).toEqual([expect.objectContaining({ text: LINE, turn_index: 1 })]);
    expect(turn).toMatchObject({ replayed: false, learnerTranscript: { text: 'Bonjour, un café s’il vous plaît' }, characterTurn: { turnId: character[0]!.id, text: LINE, sourceGloss: 'Hello! A coffee, of course. For here or to go?', audio: null }, session: { state: 'listening', lastSeq: 1 } });
    expect(sessionOf(f, sessionId)).toMatchObject({ state: 'listening', turn_count: 2, last_seq: 1 });
    // The character's reply was asked for as a stream; nothing was voiced in a session without voice.
    expect(f.h.openrouter.callsTo('/chat/completions')[0]!.body).toMatchObject({ stream: true });
    expect(f.h.openrouter.callsTo('/audio/speech')).toHaveLength(0);
    await f.h.flush();
    expect(f.h.blocked).toEqual([]);
  });

  it('a spoken turn: what was heard, the line, the turn recorded and sent while its voice is still being made, then the voice', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    f.h.openrouter.transcription = () => ({ status: 200, body: { text: 'Bonjour, je voudrais un café.', language: 'fr', duration: 0.9, segments: [{ id: 0, start: 0, end: 0.9, text: 'Bonjour, je voudrais un café.', avg_logprob: -0.2, no_speech_prob: 0.03 }], words: [], usage: { seconds: 0.9, cost: 0.0001 } } });
    const voice = gate();
    const voiced: string[] = [];
    const speak = f.h.openrouter.speech;
    f.h.openrouter.speech = async (req): Promise<ScriptedResponse> => {
      voiced.push(String(req.input));
      await voice.opened;
      return speak(req);
    };
    const answer = await stream(f, sessionId, spoken());
    expect(answer.contentType).toContain(CONVERSATION_TURN_STREAM_CONTENT_TYPE);

    const heard = await answer.next();
    expect(heard).toEqual({ event: 'heard', data: { learnerTranscript: { text: 'Bonjour, je voudrais un café.', confidence: expect.any(Number) } } });
    expect(await answer.next()).toEqual({ event: 'line', data: { text: LINE } });
    const turn = await answer.next();
    // The voice is still held: the reply is already recorded, the session has moved on, and the client has the text.
    expect(voiced).toEqual([LINE]);
    expect(turn?.event).toBe('turn');
    const data = (turn as Extract<ConversationTurnStreamEvent, { event: 'turn' }>).data;
    const row = turnsOf(f, 'character')[0]!;
    expect(row).toMatchObject({ text: LINE, turn_index: 1 });
    expect(data).toMatchObject({ replayed: false, speech: { speechDetected: true, reason: null }, learnerTranscript: { text: 'Bonjour, je voudrais un café.' }, characterTurn: { turnId: row.id, text: LINE, audio: null } });
    expect(sessionOf(f, sessionId)).toMatchObject({ state: 'listening', turn_count: 2 });

    voice.open();
    const audio = await answer.next();
    expect(audio).toEqual({ event: 'audio', data: { turnId: row.id, audio: { assetId: null, url: expect.stringMatching(/^data:audio\/[a-z]+;base64,/), durationMs: expect.anything(), synthetic: true } } });
    expect(await answer.next()).toEqual({ event: 'done', data: {} });
    expect(await answer.next()).toBeNull();
    // One voice for the turn: the one started on the line is the one that was sent. The take was transcribed once.
    expect(f.h.openrouter.callsTo('/audio/speech')).toHaveLength(1);
    // A reply no script holds is spoken live: asked of the lighter voice model, in the character's own voice.
    expect(f.h.openrouter.callsTo('/audio/speech')[0]?.body).toMatchObject({ model: 'google/gemini-3.8-flash-lite-tts', input: LINE });
    expect(f.h.openrouter.callsTo('/audio/transcriptions')).toHaveLength(1);
    await f.h.flush();
    expect(f.h.blocked).toEqual([]);
  });

  it('a voice that fails leaves the text standing: the turn is recorded, `audio` is null, the call goes on', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    f.h.openrouter.speech = () => ({ status: 500, body: { error: { message: 'voice unavailable', code: 500 } } });
    const events = await (await stream(f, sessionId, typed('Bonjour'))).rest();
    expect(names(events)).toEqual(['line', 'turn', 'audio', 'done']);
    const row = turnsOf(f, 'character')[0]!;
    expect(row).toMatchObject({ text: LINE });
    expect(dataOf(events, 'audio')).toEqual({ turnId: row.id, audio: null });
    expect(sessionOf(f, sessionId)).toMatchObject({ state: 'listening', turn_count: 2 });
    // The next turn is answered: nothing was left half done.
    const again = await (await stream(f, sessionId, typed('Sur place', { clientState: { state: 'listening', lastSeq: 1, lastCharacterTurnId: row.id } }))).rest();
    expect(names(again).slice(0, 2)).toEqual(['line', 'turn']);
    expect(turnsOf(f, 'character')).toHaveLength(2);
  });

  it('`voice: false` makes no voice, as a stream and as one JSON body', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    const events = await (await stream(f, sessionId, typed('Bonjour', { voice: false }))).rest();
    expect(names(events)).toEqual(['line', 'turn', 'done']);
    const first = turnsOf(f, 'character')[0]!;
    const whole = await send(f, sessionId, typed('Sur place', { voice: false, clientState: { state: 'listening', lastSeq: 1, lastCharacterTurnId: first.id } }));
    expect(whole.contentType).toContain('application/json');
    const parsed = TurnEnvelope.parse(await whole.json());
    if (!parsed.ok) throw new Error('expected ok');
    expect(parsed.data.characterTurn).toMatchObject({ text: LINE, audio: null });
    expect(f.h.openrouter.callsTo('/audio/speech')).toHaveLength(0);
  });

  it('without the flag the answer is the JSON body it always was, voice included', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    const whole = await send(f, sessionId, typed('Bonjour'));
    expect(whole.status).toBe(200);
    expect(whole.contentType).toContain('application/json');
    const parsed = TurnEnvelope.parse(await whole.json());
    if (!parsed.ok) throw new Error('expected ok');
    expect(parsed.data.characterTurn).toMatchObject({ text: LINE, audio: { url: expect.stringMatching(/^data:audio\//), synthetic: true } });
    expect(f.h.openrouter.callsTo('/audio/speech')).toHaveLength(1);
    // The character row is written once the voice is ready, as before.
    expect(turnsOf(f, 'character')).toHaveLength(1);
  });

  it('what is settled without the character is one JSON body: a refused request, a take without speech, a replay', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    const blank = await stream(f, sessionId, typed('   '));
    expect(blank.status).toBe(422);
    expect(blank.contentType).toContain('application/json');
    expect(await blank.json()).toMatchObject({ ok: false, error: { code: 'validation_failed' } });

    f.h.openrouter.transcription = () => ({ status: 200, body: { text: '', language: 'fr', duration: 0.9, segments: [], words: [], usage: { seconds: 0.9, cost: 0.0001 } } });
    const silent = await stream(f, sessionId, spoken());
    expect(silent.status).toBe(200);
    expect(silent.contentType).toContain('application/json');
    expect(await silent.json()).toMatchObject({ ok: true, data: { characterTurn: null, speech: { speechDetected: false } } });
    expect(f.h.db.rows('conversation_turns')).toHaveLength(0);

    const turn = typed('Bonjour');
    const first = await (await stream(f, sessionId, turn)).rest();
    expect(names(first)).toEqual(['line', 'turn', 'audio', 'done']);
    const replayed = await stream(f, sessionId, turn);
    expect(replayed.contentType).toContain('application/json');
    expect(await replayed.json()).toMatchObject({ ok: true, data: { replayed: true, characterTurn: { text: LINE, audio: null } } });
    expect(turnsOf(f, 'character')).toHaveLength(1);
    expect(f.h.openrouter.callsTo('/audio/speech')).toHaveLength(1);
  });

  it('a model that cannot answer is an `error` event with the code and status of the envelope; no reply is recorded', async () => {
    f = await setup();
    const sessionId = seedSession(f);
    f.h.openrouter.chat = () => ({ status: 401, body: { error: { message: 'No auth credentials found', code: 401 } } });
    const answer = await stream(f, sessionId, typed('Bonjour'));
    expect(answer.status).toBe(200); // the stream had begun
    const events = await answer.rest();
    expect(names(events)).toEqual(['error']);
    expect(dataOf(events, 'error')).toMatchObject({ code: 'provider_unavailable', status: 503, message: expect.any(String), traceId: expect.any(String) });
    expect(turnsOf(f, 'learner')).toHaveLength(1);
    expect(turnsOf(f, 'character')).toHaveLength(0);
  });

  it('the conversation ended while the character was writing: an `error` event (412), no late line, no voice sent', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    let ended = false;
    f.h.openrouter.betweenPieces = async () => {
      if (ended) return;
      ended = true;
      Object.assign(sessionOf(f, sessionId), { state: 'finished', ended_at: NOW() });
    };
    const events = await (await stream(f, sessionId, typed('Bonjour'))).rest();
    expect(names(events).at(-1)).toBe('error');
    expect(names(events)).not.toContain('turn');
    expect(names(events)).not.toContain('audio');
    expect(dataOf(events, 'error')).toMatchObject({ code: 'precondition_failed', status: 412, message: expect.stringContaining('This conversation has ended') });
    expect(turnsOf(f, 'character')).toHaveLength(0);
    expect(sessionOf(f, sessionId).state).toBe('finished');
    await f.h.flush();
  });

  it('a reply another request recorded first is the one sent (`replayed`), with no voice of this one', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    let answeredElsewhere = false;
    f.h.openrouter.betweenPieces = async () => {
      if (answeredElsewhere) return;
      const learner = turnsOf(f, 'learner')[0];
      if (!learner) return;
      answeredElsewhere = true;
      f.h.db.seed('conversation_turns', [{ id: crypto.randomUUID(), session_id: sessionId, turn_index: (learner.turn_index as number) + 1, speaker: 'character', client_turn_id: null, text: 'Bonjour ! Je vous écoute.', text_hash: null, audio_asset_id: null, goals: [], hints_used: 0, command: null, confidence: null, latency_ms: 800, occurred_at: NOW(), expires_at: null, created_at: NOW() }]);
    };
    const events = await (await stream(f, sessionId, typed('Bonjour'))).rest();
    expect(names(events).filter((n) => n !== 'line')).toEqual(['turn', 'done']);
    expect(dataOf(events, 'turn')).toMatchObject({ replayed: true, characterTurn: { text: 'Bonjour ! Je vous écoute.', audio: null } });
    expect(turnsOf(f, 'character')).toHaveLength(1);
    await f.h.flush();
  });

  it('a voice nobody will get is not left running: once another request has answered the turn, the voice request in flight is stopped', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    let answeredElsewhere = false;
    f.h.openrouter.betweenPieces = async () => {
      if (answeredElsewhere) return;
      const learner = turnsOf(f, 'learner')[0];
      if (!learner) return;
      answeredElsewhere = true;
      f.h.db.seed('conversation_turns', [{ id: crypto.randomUUID(), session_id: sessionId, turn_index: (learner.turn_index as number) + 1, speaker: 'character', client_turn_id: null, text: 'Bonjour ! Je vous écoute.', text_hash: null, audio_asset_id: null, goals: [], hints_used: 0, command: null, confidence: null, latency_ms: 800, occurred_at: NOW(), expires_at: null, created_at: NOW() }]);
    };
    // The voice of the line is started while the reply is written, and held here: it is in flight when the reply
    // turns out to be the other request's.
    const voice = gate();
    const speak = f.h.openrouter.speech;
    f.h.openrouter.speech = async (req): Promise<ScriptedResponse> => {
      await voice.opened;
      return speak(req);
    };
    const handle = f.h.openrouter.handle.bind(f.h.openrouter);
    let voiceRequest: Request | null = null;
    f.h.openrouter.handle = (request) => {
      if (new URL(request.url).pathname.endsWith('/audio/speech')) voiceRequest = request;
      return handle(request);
    };
    const events = await (await stream(f, sessionId, typed('Bonjour'))).rest();
    expect(names(events).filter((n) => n !== 'line')).toEqual(['turn', 'done']);
    expect(dataOf(events, 'turn')).toMatchObject({ replayed: true, characterTurn: { text: 'Bonjour ! Je vous écoute.', audio: null } });
    // Stopped with the reply that is not kept: the same stop the route's time limit gives the JSON answer.
    expect(voiceRequest).not.toBeNull();
    expect((voiceRequest as Request | null)?.signal.aborted).toBe(true);
    voice.open();
    await f.h.flush();
    expect(turnsOf(f, 'character')).toHaveLength(1);
    expect(f.h.blocked).toEqual([]);
  });

  it('a voice that is stopped is not asked of a second model, and the ledger has one row for it, not two', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    let answeredElsewhere = false;
    f.h.openrouter.betweenPieces = async () => {
      if (answeredElsewhere) return;
      const learner = turnsOf(f, 'learner')[0];
      if (!learner) return;
      answeredElsewhere = true;
      f.h.db.seed('conversation_turns', [{ id: crypto.randomUUID(), session_id: sessionId, turn_index: (learner.turn_index as number) + 1, speaker: 'character', client_turn_id: null, text: 'Bonjour ! Je vous écoute.', text_hash: null, audio_asset_id: null, goals: [], hints_used: 0, command: null, confidence: null, latency_ms: 800, occurred_at: NOW(), expires_at: null, created_at: NOW() }]);
    };
    // The voice provider as a real network behaves: a request that is stopped ends there, as a broken connection,
    // and one that is asked after the stop never leaves.
    const handle = f.h.openrouter.handle.bind(f.h.openrouter);
    const reached: unknown[] = [];
    let askedAfterTheStop = 0;
    f.h.openrouter.handle = async (request) => {
      if (!new URL(request.url).pathname.endsWith('/audio/speech')) return handle(request);
      if (request.signal.aborted) {
        askedAfterTheStop += 1;
        throw request.signal.reason;
      }
      reached.push(((await request.json()) as { model: string }).model);
      return new Promise<Response>((_resolve, reject) => request.signal.addEventListener('abort', () => reject(request.signal.reason as Error)));
    };
    const events = await (await stream(f, sessionId, typed('Bonjour'))).rest();
    expect(dataOf(events, 'turn')).toMatchObject({ replayed: true, characterTurn: { audio: null } });
    await f.h.flush();
    await new Promise((resolve) => setTimeout(resolve, 20));
    await f.h.flush();
    // The lighter model was in flight when the reply turned out to be the other request's. Nobody waits for that
    // voice: no other model is asked for it, the line is not voiced again, and no row says either was.
    expect(reached).toEqual(['google/gemini-3.8-flash-lite-tts']);
    expect(askedAfterTheStop).toBe(0);
    const voices = f.h.db.rows('ai_requests').filter((row) => row.task === 'speech_synthesis');
    expect(voices.map((row) => [row.model, row.fallback_index, row.success])).toEqual([['google/gemini-3.8-flash-lite-tts', 0, false]]);
    expect(f.h.blocked).toEqual([]);
  });

  it('a client that leaves while the character is writing: the model is stopped, nothing is recorded, the same turn asked again is answered once', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    const turn = typed('Bonjour');
    const writing = gate();
    const goOn = gate();
    let held = false;
    f.h.openrouter.betweenPieces = async () => {
      if (held) return;
      held = true;
      writing.open();
      await goOn.opened;
    };
    const answer = await stream(f, sessionId, turn);
    await writing.opened; // the character is in the middle of its reply
    await answer.leave();
    goOn.open();
    await f.h.flush(); // the work kept alive past the response has ended, without an error of its own
    expect(turnsOf(f, 'character')).toHaveLength(0);
    expect(turnsOf(f, 'learner')).toHaveLength(1);
    expect(f.h.openrouter.callsTo('/audio/speech')).toHaveLength(0);
    expect(sessionOf(f, sessionId).state).not.toBe('finished');

    // The app asks the same turn again (same id): one learner line, one reply, its voice.
    const again = await (await stream(f, sessionId, turn)).rest();
    expect(names(again)).toEqual(['line', 'turn', 'audio', 'done']);
    expect(turnsOf(f, 'learner')).toHaveLength(1);
    expect(turnsOf(f, 'character')).toEqual([expect.objectContaining({ text: LINE })]);
    await f.h.flush();
    expect(f.h.blocked).toEqual([]);
  });

  it('a client that leaves once the reply is recorded: the reply stays, and asking again gives it back without a second one', async () => {
    f = await setup();
    const sessionId = seedSession(f, VOICE);
    const turn = typed('Bonjour');
    const voice = gate();
    const speak = f.h.openrouter.speech;
    f.h.openrouter.speech = async (req): Promise<ScriptedResponse> => {
      await voice.opened;
      return speak(req);
    };
    const answer = await stream(f, sessionId, turn);
    expect((await answer.next())?.event).toBe('line');
    expect((await answer.next())?.event).toBe('turn'); // recorded; its voice is still being made
    await answer.leave();
    voice.open();
    await f.h.flush();
    const row = turnsOf(f, 'character')[0]!;
    expect(row).toMatchObject({ text: LINE, turn_index: 1 });
    expect(sessionOf(f, sessionId)).toMatchObject({ state: 'listening', turn_count: 2 });

    const again = await stream(f, sessionId, turn);
    expect(again.contentType).toContain('application/json');
    expect(await again.json()).toMatchObject({ ok: true, data: { replayed: true, characterTurn: { turnId: row.id, text: LINE } } });
    expect(turnsOf(f, 'character')).toHaveLength(1);
    // The character was asked once (it alone is read as a stream; the other requests are the language check's).
    expect(f.h.openrouter.callsTo('/chat/completions').filter((c) => c.body?.stream === true)).toHaveLength(1);
    expect(f.h.blocked).toEqual([]);
  });

  it('the web app, on another origin, can read the stream: it carries the cross-origin headers of every answer', async () => {
    f = await setup();
    const sessionId = seedSession(f);
    const origin = 'https://admin.example.test';
    const res = await f.h.ctx.app.request(`/v1/ai/conversation/${sessionId}/turn`, {
      method: 'POST',
      headers: { authorization: `Bearer ${f.token}`, 'content-type': 'application/json', origin },
      body: JSON.stringify({ ...typed('Bonjour'), stream: true }),
    });
    expect(res.headers.get('content-type')).toContain(CONVERSATION_TURN_STREAM_CONTENT_TYPE);
    expect(res.headers.get('access-control-allow-origin')).toBe(origin);
    expect(res.headers.get('access-control-allow-credentials')).toBe('true');
    expect(res.headers.get('x-request-id')).toBeTruthy();
    // Proxies must not hold the events back or rewrite them.
    expect(res.headers.get('cache-control')).toBe('no-cache, no-transform');
    expect(await res.text()).toContain('event: done');
    await f.h.flush();
  });
});
