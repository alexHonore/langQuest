import { describe, expect, it, vi } from 'vitest';
import type { AudioOutput, SpeechRecognizer, SpeechSynthesizer, TranscriptResult, VoiceSessionConfig } from '@langquest/contracts';
import { ShortLivedSessionSchema } from '@langquest/contracts';
import { CHARACTER_ID, SESSION_ID, conversationContext, mockFetch, persona } from '../test-support/fakes';
import { OpenRouterClient } from '../openrouter/client';
import { MemoryAiRequestSink } from '../reasoner';
import bank from '../semantic/course-answers.json';
import { OpenRouterSpeechRecognizer } from '../speech/stt';
import { OpenRouterSpeechSynthesizer } from '../speech/tts';
import type { CharacterResponder } from '../conversation/character-agent';
import { DuplexProviderStub } from './duplex-stub';
import { CancelledError, MAX_EARLY_VOICES, PipelineRealtimeProvider, createCancellationToken, type PipelineSynthesizer } from './pipeline';
import { signSessionTicket, verifySessionTicket } from './tickets';

const SECRET = 'a-very-long-ticket-secret-for-tests';

describe('session tickets', () => {
  it('signs and verifies, rejects tampering and expiry', async () => {
    const now = Date.UTC(2026, 9, 14, 12, 0, 0);
    const { token, expiresAt } = await signSessionTicket({ sessionId: SESSION_ID, userId: 'u1', enrollmentId: conversationContext('french').language.enrollmentId, pipeline: 'stt_llm_tts', ttlSeconds: 60, now }, SECRET);
    expect(expiresAt).toBe(new Date(now + 60_000).toISOString());
    const ok = await verifySessionTicket(token, SECRET, now + 1000);
    expect(ok).toMatchObject({ ok: true, payload: { sessionId: SESSION_ID, userId: 'u1', pipeline: 'stt_llm_tts' } });
    expect(await verifySessionTicket(token, SECRET, now + 61_000)).toEqual({ ok: false, reason: 'expired' });
    expect(await verifySessionTicket(token, 'another-secret-that-is-long', now)).toEqual({ ok: false, reason: 'bad_signature' });
    const [body, sig] = token.split('.') as [string, string];
    const tampered = `${body.slice(0, -2)}AA.${sig}`;
    expect((await verifySessionTicket(tampered, SECRET, now)).ok).toBe(false);
    expect(await verifySessionTicket('garbage', SECRET, now)).toEqual({ ok: false, reason: 'malformed' });
    expect(token).not.toContain(SECRET);
    await expect(signSessionTicket({ sessionId: SESSION_ID, userId: 'u', enrollmentId: SESSION_ID, pipeline: 'duplex' }, 'short')).rejects.toThrow(/16/);
  });
});

describe('cancellation tokens', () => {
  it('cancels once, notifies listeners and links to a parent signal', () => {
    const parent = new AbortController();
    const token = createCancellationToken(parent.signal);
    const seen: string[] = [];
    token.onCancel((r) => seen.push(r));
    expect(token.cancelled).toBe(false);
    token.cancel('barge_in');
    token.cancel('again');
    expect(token.reason).toBe('barge_in');
    expect(seen).toEqual(['barge_in']);
    expect(() => token.throwIfCancelled()).toThrow(CancelledError);
    const child = createCancellationToken(parent.signal);
    parent.abort();
    expect(child.reason).toBe('parent_aborted');
  });
});

const recognizer = (text: string, delay = 0): SpeechRecognizer => ({
  provider: 'fake-stt',
  supports: async (locale) => ({ supported: !locale.startsWith('rw'), reasons: locale.startsWith('ar-MA') ? ['not_benchmarked'] : [], features: { word: true, phoneme: false, tone: false, prosody: false, streaming: false, interruptible: false, codeSwitch: true, multiSpeaker: false }, latencyClass: 'interactive', effectiveLocale: locale, qualityEstimate: 0.6, provider: 'fake-stt', notes: ['stt note'] }),
  transcribe: async (_a, locale): Promise<TranscriptResult> => {
    await new Promise((r) => setTimeout(r, delay));
    return { text, segments: [], confidence: 0.8, detectedLanguage: null, requestedLocale: locale, provider: 'fake-stt', model: 'm', durationMs: 900, languageMismatch: false };
  },
});
const synthesizer = (calls: string[]): SpeechSynthesizer => ({
  provider: 'fake-tts',
  supports: async (locale) => ({ supported: !locale.startsWith('rw') && !locale.startsWith('ln'), reasons: [], features: { word: false, phoneme: false, tone: false, prosody: false, streaming: true, interruptible: false, codeSwitch: false, multiSpeaker: false }, latencyClass: 'realtime', effectiveLocale: locale, qualityEstimate: 0.7, provider: 'fake-tts', notes: ['tts note'] }),
  synthesize: async (text, _l, voiceId): Promise<AudioOutput> => {
    calls.push(text);
    return { encoding: 'pcm16', sampleRateHz: 24_000, durationMs: 800, assetId: null, url: null, base64: 'AAAA', provider: 'fake-tts', voiceId, synthetic: true, cached: false };
  },
});
const agent = (text: string, onRespond?: () => void): CharacterResponder => ({
  respond: async (input) => {
    onRespond?.();
    input.signal?.throwIfAborted();
    return {
      turn: { turnId: '66666666-6666-4666-8666-666666666666', characterId: CHARACTER_ID, text, transliteration: null, sourceGloss: null, expression: 'talking', respondsToCommand: null, tentativeObjectiveIds: [], audio: null, endsConversation: false, model: null, latencyMs: 5 },
      guard: null,
      usedRecoveryLine: false,
      playbackRate: 1,
      model: null,
    };
  },
});

const config = (locale: string, mode: VoiceSessionConfig['mode'] = 'hands_free'): VoiceSessionConfig => ({
  sessionId: SESSION_ID,
  context: conversationContext('arabic-moroccan'),
  mode,
  interruptible: true,
  locale,
  voiceId: 'ary-f-1',
  inputEncoding: 'pcm16',
  outputEncoding: 'pcm16',
  maxSessionMs: 600_000,
  maxTurnMs: 20_000,
  speechRetention: 'none',
});

describe('PipelineRealtimeProvider', () => {
  it('supports() combines STT/TTS, carries limited flags and enforces variety boundary', async () => {
    const p = new PipelineRealtimeProvider({ recognizer: recognizer('x'), synthesizer: synthesizer([]), characterAgent: agent('y'), ticketSecret: SECRET });
    const cap = await p.supports('ar-MA', true);
    expect(cap).toMatchObject({ supported: true, reasons: ['not_benchmarked'], features: { interruptible: true, streaming: true }, effectiveLocale: 'ar-MA', qualityEstimate: 0.6 });
    expect((await p.supports('rw-RW', true)).supported).toBe(false);
    expect((await p.supports('ln-CD', true)).notes[0]).toMatch(/text-only/);
    expect((await p.supports('es', true)).reasons).toEqual(['locale_unsupported']);
  });

  it('serves Eastern Arabic (ar-SY / ar-LB) with the real synthesizer and recognizer, within the variety boundary', async () => {
    const { fetchImpl } = mockFetch([]);
    const client = new OpenRouterClient({ apiKey: 'k', fetch: fetchImpl, sleep: async () => {}, maxRetries: 0 });
    const p = new PipelineRealtimeProvider({ recognizer: new OpenRouterSpeechRecognizer({ client }), synthesizer: new OpenRouterSpeechSynthesizer({ client }), characterAgent: agent('y'), ticketSecret: SECRET });
    for (const locale of ['ar-SY', 'ar-LB', 'ar-MA', 'ar-EG', 'ar']) {
      const cap = await p.supports(locale, true);
      expect(cap.supported, locale).toBe(true);
      expect(cap.reasons).not.toContain('variety_boundary');
    }
  });

  it('createSession issues a short-lived signed ticket with the pipeline kind and VAD for hands-free', async () => {
    const p = new PipelineRealtimeProvider({ recognizer: recognizer('x'), synthesizer: synthesizer([]), characterAgent: agent('y'), ticketSecret: SECRET, connectUrl: (id) => `wss://rt.example/${id}` });
    const s = await p.createSession(config('ar-MA'), { userId: 'u1' });
    expect(() => ShortLivedSessionSchema.parse(s)).not.toThrow();
    expect(s).toMatchObject({ pipeline: 'stt_llm_tts', provider: 'pipeline_stt_llm_tts', connectUrl: `wss://rt.example/${SESSION_ID}`, vad: { silenceMs: 700, minSpeechMs: 250 } });
    const v = await verifySessionTicket(s.clientToken, SECRET);
    expect(v).toMatchObject({ ok: true, payload: { userId: 'u1', pipeline: 'stt_llm_tts' } });
    expect((await p.createSession(config('ar-MA', 'push_to_talk'))).vad).toBeNull();
    await expect(p.createSession(config('rw-RW'))).rejects.toThrow(/unavailable/);
    expect((await p.createSession(config('rw-RW', 'text_only'))).pipeline).toBe('text_only');
  });

  it('createSession honours text_only even when speech is supported for the variety', async () => {
    const p = new PipelineRealtimeProvider({ recognizer: recognizer('x'), synthesizer: synthesizer([]), characterAgent: agent('y'), ticketSecret: SECRET });
    expect((await p.supports('ar-MA', true)).supported).toBe(true);
    const s = await p.createSession(config('ar-MA', 'text_only'), { userId: 'u1' });
    expect(() => ShortLivedSessionSchema.parse(s)).not.toThrow();
    expect(s).toMatchObject({ pipeline: 'text_only', vad: null });
    expect(await verifySessionTicket(s.clientToken, SECRET)).toMatchObject({ ok: true, payload: { pipeline: 'text_only', userId: 'u1' } });
    // Unknown / ambiguous locales are refused in text-only mode too (no silent variety guess).
    await expect(p.createSession(config('es', 'text_only'))).rejects.toThrow(/unavailable/);
  });

  it('runs STT → LLM → TTS with latency hooks', async () => {
    const tts: string[] = [];
    const p = new PipelineRealtimeProvider({ recognizer: recognizer('بغيت قهوة'), synthesizer: synthesizer(tts), characterAgent: agent('واخا، قهوة وحدة!'), ticketSecret: SECRET });
    const hooks = { stt: 0, llm: 0, audio: 0, done: null as unknown };
    const token = createCancellationToken();
    const res = await p.runTurn({ config: config('ar-MA'), persona, learnerInput: { kind: 'audio', assetId: '55555555-5555-4555-8555-555555555555', durationMs: 900, transcriptHint: null }, audio: { source: 'inline', base64: 'AAAA', encoding: 'wav', sampleRateHz: 16000 }, lastCharacterText: null, token, hooks: { onSttComplete: () => (hooks.stt += 1), onLlmComplete: () => (hooks.llm += 1), onFirstAudio: () => (hooks.audio += 1), onTurnComplete: (s) => (hooks.done = s) } });
    expect(res.transcript?.text).toBe('بغيت قهوة');
    expect(res.turn?.text).toBe('واخا، قهوة وحدة!');
    expect(res.turn?.audio).toMatchObject({ synthetic: true, durationMs: 800 });
    expect(res.audio?.base64).toBe('AAAA');
    expect(tts).toEqual(['واخا، قهوة وحدة!']);
    expect(hooks).toMatchObject({ stt: 1, llm: 1, audio: 1 });
    expect(res.latency).toMatchObject({ cancelled: false, fallbackUsed: false });
    expect(res.latency.timeToFirstAudioMs).not.toBeNull();
  });

  it('barge-in cancellation stops before the LLM/TTS stages and never produces a reply', async () => {
    const tts: string[] = [];
    const token = createCancellationToken();
    let agentCalls = 0;
    const p = new PipelineRealtimeProvider({ recognizer: recognizer('x', 5), synthesizer: synthesizer(tts), characterAgent: agent('y', () => (agentCalls += 1)), ticketSecret: SECRET });
    const run = p.runTurn({ config: config('ar-MA'), persona, learnerInput: { kind: 'audio', assetId: '55555555-5555-4555-8555-555555555555', durationMs: 900, transcriptHint: null }, audio: { source: 'inline', base64: 'AAAA', encoding: 'wav', sampleRateHz: 16000 }, lastCharacterText: null, token });
    token.cancel('barge_in');
    const res = await run;
    expect(res.cancelled).toBe(true);
    expect(res.turn).toBeNull();
    expect(res.audio).toBeNull();
    expect(tts).toEqual([]);
    expect(agentCalls).toBe(0);
    expect(res.latency.cancelReason).toBe('barge_in');
  });

  it('text-only mode skips synthesis', async () => {
    const tts: string[] = [];
    const p = new PipelineRealtimeProvider({ recognizer: recognizer('x'), synthesizer: synthesizer(tts), characterAgent: agent('y'), ticketSecret: SECRET });
    const res = await p.runTurn({ config: config('ar-MA', 'text_only'), persona, learnerInput: { kind: 'text', text: 'سلام' }, lastCharacterText: null, token: createCancellationToken() });
    expect(res.turn?.text).toBe('y');
    expect(res.audio).toBeNull();
    expect(tts).toEqual([]);
  });
});

describe('PipelineRealtimeProvider: text first, voice started early', () => {
  interface Voiced { text: string; rate: number | undefined; cacheScope: string | undefined }
  /** A voice that records what it was asked for, and can be made to fail on chosen calls. */
  const voice = (voiced: Voiced[], timeline: string[] = [], failOn: number[] = []): PipelineSynthesizer => ({
    ...synthesizer([]),
    synthesize: async (text, _l, voiceId, options): Promise<AudioOutput> => {
      voiced.push({ text, rate: options?.rate, cacheScope: options?.cacheScope });
      timeline.push(`voice:${text}`);
      if (failOn.includes(voiced.length)) throw new Error('voice provider down');
      return { encoding: 'pcm16', sampleRateHz: 24_000, durationMs: 800, assetId: null, url: null, base64: `audio of ${text}`, provider: 'fake-tts', voiceId, synthetic: true, cached: false };
    },
  });
  /** A character that announces drafts and lines the way the real one does, then gives its final turn. */
  const speaker = (script: { drafts?: string[]; lines?: string[]; final: string; rate?: number; prepared?: boolean }, timeline: string[] = [], seen: { onDraft?: boolean; onLine?: boolean } = {}): CharacterResponder => ({
    respond: async (input) => {
      seen.onDraft = !!input.onDraft;
      seen.onLine = !!input.onLine;
      for (const draft of script.drafts ?? []) input.onDraft?.(draft);
      for (const line of script.lines ?? []) input.onLine?.(line);
      await Promise.resolve();
      timeline.push('reply written');
      return {
        turn: { turnId: '66666666-6666-4666-8666-666666666666', characterId: CHARACTER_ID, text: script.final, transliteration: null, sourceGloss: null, expression: 'talking', respondsToCommand: null, tentativeObjectiveIds: [], audio: null, endsConversation: false, model: null, latencyMs: 5 },
        guard: null, usedRecoveryLine: false, playbackRate: script.rate ?? 1, model: null, ...(script.prepared ? { preparedSpeech: true } : {}),
      };
    },
  });
  const run = (p: PipelineRealtimeProvider, extra: Partial<Parameters<PipelineRealtimeProvider['runTurn']>[0]> = {}) =>
    p.runTurn({ config: config('ar-MA'), persona, learnerInput: { kind: 'text', text: 'سلام' }, lastCharacterText: null, token: createCancellationToken(), ...extra });
  const provider = (characterAgent: CharacterResponder, synth: PipelineSynthesizer) => new PipelineRealtimeProvider({ recognizer: recognizer('x'), synthesizer: synth, characterAgent, ticketSecret: SECRET });

  it('starts the voice as soon as the line is written and uses it when the reply ends with that line', async () => {
    const voiced: Voiced[] = [];
    const timeline: string[] = [];
    const res = await run(provider(speaker({ drafts: ['واخا!'], lines: ['واخا!'], final: 'واخا!' }, timeline), voice(voiced, timeline)));
    // Asked once, and before the reply was complete.
    expect(voiced).toEqual([{ text: 'واخا!', rate: 1, cacheScope: 'none' }]);
    expect(timeline).toEqual(['voice:واخا!', 'reply written']);
    expect(res.audio?.base64).toBe('audio of واخا!');
    expect(res.turn?.audio).toMatchObject({ synthetic: true, durationMs: 800 });
    expect(res.latency.voiceStartedEarly).toBe(true);
  });

  it('voices the final line when it is not the draft: the early voice is never played', async () => {
    const voiced: Voiced[] = [];
    const res = await run(provider(speaker({ drafts: ['مسودة'], final: 'واخا، قهوة وحدة!' }), voice(voiced)));
    expect(voiced.map((v) => v.text)).toEqual(['مسودة', 'واخا، قهوة وحدة!']);
    expect(res.audio?.base64).toBe('audio of واخا، قهوة وحدة!');
    expect(res.latency.voiceStartedEarly).toBe(false);
  });

  it('starts at most two voices on drafts, and none twice for the same line', async () => {
    expect(MAX_EARLY_VOICES).toBe(2);
    const voiced: Voiced[] = [];
    const res = await run(provider(speaker({ drafts: ['a', 'a', 'b', 'c'], final: 'c' }), voice(voiced)));
    expect(voiced.map((v) => v.text)).toEqual(['a', 'b', 'c']);
    expect(res.audio?.base64).toBe('audio of c');
    expect(res.latency.voiceStartedEarly).toBe(false);
  });

  it('an early voice that fails is not an error of the turn: the line is voiced again', async () => {
    const voiced: Voiced[] = [];
    const res = await run(provider(speaker({ drafts: ['واخا!'], final: 'واخا!' }), voice(voiced, [], [1])));
    expect(voiced.map((v) => v.text)).toEqual(['واخا!', 'واخا!']);
    expect(res.audio?.base64).toBe('audio of واخا!');
    expect(res.latency.voiceStartedEarly).toBe(false);
  });

  it('still fails the turn when the voice of the final line fails (as before)', async () => {
    await expect(run(provider(speaker({ final: 'واخا!' }), voice([], [], [1])))).rejects.toThrow('voice provider down');
  });

  it('never plays a normal-speed early voice for a slowed line or a prepared one', async () => {
    const slow: Voiced[] = [];
    await run(provider(speaker({ drafts: ['واخا!'], final: 'واخا!', rate: 0.75 }), voice(slow)));
    expect(slow).toEqual([{ text: 'واخا!', rate: 1, cacheScope: 'none' }, { text: 'واخا!', rate: 0.75, cacheScope: 'none' }]);
    const prepared: Voiced[] = [];
    await run(provider(speaker({ drafts: ['واخا!'], final: 'واخا!', prepared: true }), voice(prepared)));
    expect(prepared.at(-1)).toEqual({ text: 'واخا!', rate: 1, cacheScope: 'shared_approved' });
  });

  it('asks for every voice of a turn as a live one; what the course holds is still asked as shared approved content', async () => {
    const asked: Array<{ text: string; live: boolean | undefined; cacheScope: string | undefined }> = [];
    const synth: PipelineSynthesizer = {
      ...synthesizer([]),
      synthesize: async (text, _l, voiceId, options): Promise<AudioOutput> => {
        asked.push({ text, live: options?.live, cacheScope: options?.cacheScope });
        return { encoding: 'pcm16', sampleRateHz: 24_000, durationMs: 800, assetId: null, url: null, base64: `audio of ${text}`, provider: 'fake-tts', voiceId, synthetic: true, cached: false };
      },
    };
    // The voice started on a draft, the voice of the final line, a slowed replay, a prepared line.
    await run(provider(speaker({ drafts: ['مسودة'], final: 'واخا!' }), synth));
    await run(provider(speaker({ final: 'واخا!', rate: 0.75 }), synth));
    await run(provider(speaker({ final: 'واخا!', prepared: true }), synth));
    expect(asked).toEqual([
      { text: 'مسودة', live: true, cacheScope: 'none' },
      { text: 'واخا!', live: true, cacheScope: 'none' },
      { text: 'واخا!', live: true, cacheScope: 'none' },
      { text: 'واخا!', live: true, cacheScope: 'shared_approved' },
    ]);
  });

  it('with the real synthesizer, a reply no script holds is asked of the lighter voice model, once, in the character\'s own voice', async () => {
    const { fetchImpl, calls } = mockFetch([{ match: (u) => u.endsWith('/audio/speech'), respond: () => new Response(new Uint8Array(48_000), { status: 200, headers: { 'content-type': 'audio/pcm;rate=24000;channels=1' } }) }]);
    const client = new OpenRouterClient({ apiKey: 'k', fetch: fetchImpl, sleep: async () => {}, maxRetries: 0 });
    const res = await run(provider(speaker({ drafts: ['واخا!'], lines: ['واخا!'], final: 'واخا!' }), new OpenRouterSpeechSynthesizer({ client })));
    expect(calls.map((call) => call.body)).toMatchObject([{ model: 'google/gemini-3.8-flash-lite-tts', voice: 'Kore', response_format: 'pcm', input: 'واخا!' }]);
    expect(res.audio).toMatchObject({ voiceId: 'ary-f-1', encoding: 'pcm16', durationMs: 1000 });
    expect(res.latency.voiceStartedEarly).toBe(true);
  });

  const LIGHTER = 'google/gemini-3.8-flash-lite-tts';
  const COURSE = 'google/gemini-3.8-flash-tts';
  const sound = () => new Response(new Uint8Array(48_000), { status: 200, headers: { 'content-type': 'audio/pcm;rate=24000;channels=1' } });
  const refused = (status: number, message: string) => new Response(JSON.stringify({ error: { message, code: status } }), { status, headers: { 'content-type': 'application/json' } });
  const asks = (init?: RequestInit) => JSON.parse(String(init?.body)) as { model: string; input: string };

  it('with the real synthesizer, a line of the mission\'s own script keeps the model of the course\'s recordings', async () => {
    // A real line of a real mission, for the variety and the learner's language of this call.
    const context = conversationContext('arabic-moroccan');
    const [missionId, , , ...rest] = Object.keys(bank.help).find((key) => key.includes(`|${context.language.targetVariety}|${context.language.sourceLanguage}|`))!.split('|');
    const line = rest.join('|');
    const { fetchImpl, calls } = mockFetch([{ match: (u) => u.endsWith('/audio/speech'), respond: sound }]);
    const client = new OpenRouterClient({ apiKey: 'k', fetch: fetchImpl, sleep: async () => {}, maxRetries: 0 });
    const turn = (missionId: string | null) => run(provider(speaker({ final: line }), new OpenRouterSpeechSynthesizer({ client })), { config: { ...config('ar-MA'), context: { ...context, missionId } } });
    await turn(missionId!);
    // The same words in a call that has no script are a reply like any other.
    await turn(null);
    expect(calls.map((call) => call.body)).toMatchObject([{ model: COURSE, input: line }, { model: LIGHTER, input: line }]);
  });

  it('a voice started on a draft that was written again is not asked of a second model: nobody will hear it', async () => {
    const asked: Array<[string, string]> = [];
    let voiceOfTheFinalLineAsked!: () => void;
    const untilThen = new Promise<void>((resolve) => { voiceOfTheFinalLineAsked = resolve; });
    const client = new OpenRouterClient({ apiKey: 'k', sleep: async () => {}, fetch: async (_url, init) => {
      const { model, input } = asks(init);
      asked.push([input, model]);
      if (input !== 'مسودة') {
        voiceOfTheFinalLineAsked();
        return sound();
      }
      // The lighter model refuses the draft, but only once the final line is known to be another text.
      await untilThen;
      return refused(400, 'Voice Kore is not supported');
    } });
    const sink = new MemoryAiRequestSink();
    const res = await run(provider(speaker({ drafts: ['مسودة'], final: 'واخا!' }), new OpenRouterSpeechSynthesizer({ client, sink })));
    expect(res.audio).toMatchObject({ durationMs: 1000 });
    await vi.waitFor(() => expect(sink.records).toHaveLength(2));
    expect(asked).toEqual([['مسودة', LIGHTER], ['واخا!', LIGHTER]]);
    expect(sink.records.map((r) => r.model)).toEqual([LIGHTER, LIGHTER]);
  });

  it('a draft that is the final line keeps its safety net: the learner is waiting for that voice', async () => {
    const asked: Array<[string, string]> = [];
    const client = new OpenRouterClient({ apiKey: 'k', sleep: async () => {}, fetch: async (_url, init) => {
      const { model, input } = asks(init);
      asked.push([input, model]);
      return model === LIGHTER ? refused(400, 'Voice Kore is not supported') : sound();
    } });
    const res = await run(provider(speaker({ drafts: ['واخا!'], lines: ['واخا!'], final: 'واخا!' }), new OpenRouterSpeechSynthesizer({ client })));
    expect(asked).toEqual([['واخا!', LIGHTER], ['واخا!', COURSE]]);
    expect(res.audio).toMatchObject({ durationMs: 1000 });
    expect(res.latency.voiceStartedEarly).toBe(true);
  });

  it('a turn that is cancelled while its voice is on the way asks no second voice model', async () => {
    const token = createCancellationToken();
    const asked: string[] = [];
    const client = new OpenRouterClient({ apiKey: 'k', sleep: async () => {}, fetch: async (_url, init) => {
      asked.push(asks(init).model);
      // The learner speaks over the reply while the lighter model is asked; its request is not stopped, and fails.
      token.cancel('barge_in');
      return refused(503, 'Provider returned error');
    } });
    const res = await run(provider(speaker({ final: 'واخا!' }), new OpenRouterSpeechSynthesizer({ client })), { token });
    expect(res).toMatchObject({ cancelled: true, audio: null, turn: null });
    expect(asked).toEqual([LIGHTER]);
  });

  it('a turn that ends without its voice leaves no draft voice asking a second model', async () => {
    const asked: Array<[string, string]> = [];
    let replyFailed!: () => void;
    const untilThen = new Promise<void>((resolve) => { replyFailed = resolve; });
    const client = new OpenRouterClient({ apiKey: 'k', sleep: async () => {}, fetch: async (_url, init) => {
      const { model, input } = asks(init);
      asked.push([input, model]);
      await untilThen;
      return refused(503, 'Provider returned error');
    } });
    const sink = new MemoryAiRequestSink();
    const failing: CharacterResponder = {
      respond: async (input) => {
        input.onDraft?.('مسودة');
        throw new Error('the character could not answer');
      },
    };
    await expect(run(provider(failing, new OpenRouterSpeechSynthesizer({ client, sink })))).rejects.toThrow('the character could not answer');
    replyFailed();
    await vi.waitFor(() => expect(sink.records).toHaveLength(1));
    expect(asked).toEqual([['مسودة', LIGHTER]]);
  });

  it('tells a caller the line, then the whole reply, then the voice, in that order', async () => {
    const order: string[] = [];
    const res = await run(provider(speaker({ drafts: ['واخا!'], lines: ['واخا!'], final: 'واخا!' }), voice([])), {
      hooks: {
        onLine: (text) => void order.push(`line:${text}`),
        onReply: ({ turn, playbackRate, speech }) => void order.push(`reply:${turn.text}:${playbackRate}:${turn.audio === null ? 'no voice yet' : 'voice'}:${speech === null ? 'typed' : 'spoken'}`),
        onLlmComplete: () => void order.push('written'),
        onFirstAudio: () => void order.push('voice'),
        onTurnComplete: () => void order.push('done'),
      },
    });
    expect(order).toEqual(['line:واخا!', 'written', 'reply:واخا!:1:no voice yet:typed', 'voice', 'done']);
    expect(res.latency.lineMs).not.toBeNull();
    expect(res.latency.lineMs).toBeLessThanOrEqual(res.latency.totalMs);
  });

  it('asks the character for its line only when someone uses it', async () => {
    const withVoice: { onDraft?: boolean; onLine?: boolean } = {};
    await run(provider(speaker({ final: 'y' }, [], withVoice), voice([])));
    expect(withVoice).toEqual({ onDraft: true, onLine: false });
    const textOnly: { onDraft?: boolean; onLine?: boolean } = {};
    const voiced: Voiced[] = [];
    const lines: string[] = [];
    const res = await run(provider(speaker({ drafts: ['y'], lines: ['y'], final: 'y' }, [], textOnly), voice(voiced)), { textOnly: true });
    expect(textOnly).toEqual({ onDraft: false, onLine: false });
    expect(voiced).toEqual([]);
    expect(res.audio).toBeNull();
    expect(res.latency.lineMs ?? null).toBeNull();
    // Text only, with a caller that shows the line: the line is announced, nothing is voiced.
    const shown: { onDraft?: boolean; onLine?: boolean } = {};
    await run(provider(speaker({ drafts: ['y'], lines: ['y'], final: 'y' }, [], shown), voice(voiced)), { textOnly: true, hooks: { onLine: (text) => void lines.push(text) } });
    expect(shown).toEqual({ onDraft: false, onLine: true });
    expect(lines).toEqual(['y']);
    expect(voiced).toEqual([]);
  });

  it('a learner who interrupts while the reply is written gets no reply, and the early voice harms nothing', async () => {
    const voiced: Voiced[] = [];
    const token = createCancellationToken();
    const interrupting: CharacterResponder = {
      respond: async (input) => {
        input.onDraft?.('واخا!');
        token.cancel('barge_in');
        return speaker({ final: 'واخا!' }).respond(input);
      },
    };
    const replies: string[] = [];
    const res = await run(provider(interrupting, voice(voiced, [], [1])), { token, hooks: { onReply: ({ turn }) => void replies.push(turn.text) } });
    expect(res.turn).toBeNull();
    expect(res.audio).toBeNull();
    expect(res.latency).toMatchObject({ cancelled: true, cancelReason: 'barge_in' });
    expect(replies).toEqual([]);
    expect(voiced.map((v) => v.text)).toEqual(['واخا!']);
  });
});

describe('DuplexProviderStub', () => {
  it('never pretends to support duplex voice unless a delegate is configured', async () => {
    const stub = new DuplexProviderStub();
    expect(stub.configured).toBe(false);
    expect(await stub.supports('fr-FR', true)).toMatchObject({ supported: false, reasons: ['provider_disabled'] });
    await expect(stub.createSession(config('fr-FR'))).rejects.toMatchObject({ code: 'capability_unsupported' });
    const delegate = new PipelineRealtimeProvider({ recognizer: recognizer('x'), synthesizer: synthesizer([]), characterAgent: agent('y'), ticketSecret: SECRET });
    const wrapped = new DuplexProviderStub({ delegate });
    expect(wrapped.configured).toBe(true);
    expect((await wrapped.supports('fr-FR', true)).supported).toBe(true);
  });
});
