import { describe, expect, it } from 'vitest';
import type { ChatCompletionRequest, ChatCompletionResult } from '../openrouter/client';
import { ModelProfileRegistry } from '../profiles';
import { MemoryAiRequestSink } from '../reasoner';
import { LlmPronunciationJudge, PRONUNCIATION_REPORT_MAX_TAKES, PronunciationJudgeError, bandFor, judgePrompt, parseJudgement, parseReport, reportPrompt } from './pronunciation-judge';

const answer = (content: string): ChatCompletionResult =>
  ({
    requestId: 'r',
    generationId: null,
    model: 'google/gemini-3.8-flash',
    provider: 'google',
    content,
    finishReason: 'stop',
    usage: { inputTokens: 900, outputTokens: 200, cachedTokens: null, reportedCostUsd: 0.002 },
    estimatedCostUsd: 0.002,
    latencyMs: 4200,
    fallbackIndex: 0,
    attempts: 1,
  }) as ChatCompletionResult;

const silentH = JSON.stringify({
  targetIpa: 'ˈola ˈbwenos ˈdias',
  heardIpa: 'ˈxola ˈbwenos ˈdias',
  heard: 'Jola, buenos días',
  matchesTarget: true,
  score: 75,
  words: [
    { word: 'Hola', status: 'mispronounced', tip: 'Le h ne se prononce pas : dites « ola ».' },
    { word: 'buenos', status: 'good', tip: null },
    { word: 'días', status: 'good', tip: '' },
  ],
  summary: 'Bien compris, mais le h de « Hola » est prononcé.',
  tip: 'Gardez le h muet.',
});

const input = { audio: { bytes: new Uint8Array([82, 73, 70, 70]), format: 'wav' as const }, targetText: 'Hola, buenos días.', varietyName: 'Spanish (Spain, Castilian)', sourceLanguage: 'fr' };

describe('AI pronunciation feedback (a listening model)', () => {
  it('asks for IPA of what is heard before comparing, typical errors of the learner, tips in their language', () => {
    const prompt = judgePrompt({ targetText: 'السلام عليكم', transliteration: 'salam 3alikom', varietyName: 'Moroccan Arabic (Darija)', sourceLanguage: 'fr' });
    expect(prompt).toContain('learners whose first language is French, learning Moroccan Arabic (Darija)');
    expect(prompt).toContain('"السلام عليكم" (romanized: "salam 3alikom")');
    expect(prompt).toContain('Do NOT assume the learner said it correctly');
    expect(prompt.indexOf('"heardIpa"')).toBeGreaterThan(prompt.indexOf('"targetIpa"'));
    expect(prompt).toContain('as if you did not know the target');
    expect(prompt).toContain('in French, simply, for a beginner');
  });

  it('reads the JSON even inside a code fence; anything else is no judgement', () => {
    expect(parseJudgement('```json\n' + silentH + '\n```')?.score).toBe(75);
    expect(parseJudgement('I could not hear anything.')).toBeNull();
    expect(parseJudgement('{"score": "high"}')).toBeNull();
  });

  it('bands: off target whatever the sound when the phrase was not said', () => {
    expect(bandFor(97, true)).toBe('native_like');
    expect(bandFor(62, true)).toBe('clear_accent');
    expect(bandFor(40, true)).toBe('hard_to_understand');
    expect(bandFor(20, true)).toBe('off_target');
    expect(bandFor(95, false)).toBe('off_target');
  });

  it('sends the take as an audio part with the prompt, and returns the judgement; the cost is recorded', async () => {
    const sent: ChatCompletionRequest[] = [];
    const sink = new MemoryAiRequestSink();
    const judge = new LlmPronunciationJudge({ client: { chatCompletions: async (req) => (sent.push(req), answer(silentH)) }, sink });
    const result = await judge.judge(input, { enrollmentId: 'e-1' });
    const message = sent[0]!.messages[0]!;
    expect(Array.isArray(message.content)).toBe(true);
    const parts = message.content as readonly { type: string }[];
    expect(parts.map((p) => p.type)).toEqual(['text', 'input_audio']);
    expect(parts[1]).toEqual({ type: 'input_audio', input_audio: { data: 'UklGRg==', format: 'wav' } });
    expect(sent[0]!.models[0]).toBe('google/gemini-3.8-flash');
    expect(result).toMatchObject({ score: 75, band: 'clear_accent', matchesTarget: true, heardIpa: 'ˈxola ˈbwenos ˈdias', tip: 'Gardez le h muet.' });
    expect(result.words.map((w) => [w.word, w.status, w.tip])).toEqual([
      ['Hola', 'mispronounced', 'Le h ne se prononce pas : dites « ola ».'],
      ['buenos', 'good', null],
      ['días', 'good', null],
    ]);
    expect(sink.records[0]).toMatchObject({ task: 'pronunciation_feedback', success: true, estimatedCostUsd: 0.002, enrollmentId: 'e-1', redactedLog: { method: 'ai_listening' } });
  });

  it('listens with the pronunciation_feedback profile an admin set for the variety, else the built-in models', async () => {
    const sent: ChatCompletionRequest[] = [];
    const profiles = new ModelProfileRegistry();
    const judge = new LlmPronunciationJudge({ client: { chatCompletions: async (req) => (sent.push(req), answer(silentH)) }, profiles });
    await judge.judge({ ...input, targetVariety: 'es-ES' });
    expect(sent[0]!.models, 'the package default profile').toEqual(['google/gemini-3.8-flash', 'google/gemini-3.5-flash-lite']);
    await profiles.refresh({ load: async () => [{ ...profiles.listDefaults('pronunciation_feedback')[0]!, id: crypto.randomUUID(), targetVariety: 'es-ES', primaryModel: 'openai/gpt-audio-mini', fallbackModels: [] }] });
    await judge.judge({ ...input, targetVariety: 'es-ES' });
    expect(sent[1]!.models).toEqual(['openai/gpt-audio-mini']);
  });

  it('clamps a score out of range; an unusable answer is an error (and recorded as failed)', async () => {
    const sink = new MemoryAiRequestSink();
    const over = new LlmPronunciationJudge({ client: { chatCompletions: async () => answer(silentH.replace('"score":75', '"score":140')) } });
    expect((await over.judge(input)).score).toBe(100);
    const broken = new LlmPronunciationJudge({ client: { chatCompletions: async () => answer('Sorry.') }, sink });
    await expect(broken.judge(input)).rejects.toBeInstanceOf(PronunciationJudgeError);
    expect(sink.records[0]).toMatchObject({ success: false, errorCode: 'invalid_output' });
  });
});

describe('One pronunciation report per mission (every take in one model call)', () => {
  const take = (text: string, byte: number) => ({ audio: { bytes: new Uint8Array([82, 73, 70, byte]), format: 'wav' as const }, targetText: text });
  const takes = [take('Здравствуйте!', 1), take('Как у вас дела?', 2), take('Очень приятно.', 3)];
  const reportInput = { takes, varietyName: 'Russian', sourceLanguage: 'fr' };
  const lines = [
    { line: 2, targetIpa: 'kak u vas dʲɪˈla', heardIpa: 'kak u vas dʲɪˈla', heard: 'Как у вас дела?', matchesTarget: true, score: 92, words: [{ word: 'Как', status: 'good', tip: null }], tip: '' },
    { line: 1, targetIpa: 'ˈzdrastvʊjtʲe', heardIpa: 'zdravstvuˈjte', heard: 'Здравствуйте', matchesTarget: true, score: 64, words: [{ word: 'Здравствуйте', status: 'mispronounced', tip: 'Le premier в est muet.' }], tip: 'Dites « ZDRAST-vouï-té ».' },
    { line: 3, targetIpa: 'ˈot͡ɕɪnʲ prʲɪˈjatnə', heardIpa: 'ot͡ɕenʲ prʲiˈjatno', heard: 'Очень приятно', matchesTarget: true, score: 58, words: [{ word: 'приятно', status: 'mispronounced', tip: 'Le o final se dit « a ».' }], tip: '« pri-YAT-na »' },
  ];
  const report = JSON.stringify({
    lines,
    summary: 'Clair, avec un accent.',
    strengths: ['Le rythme de « Как у вас дела? »', '', 'Le р roulé'],
    focus: [
      { title: 'Les o non accentués', tip: 'Un o hors de l’accent se dit « a ».', lines: [3, 3, 9] },
      { title: 'Les lettres muettes', tip: 'Le premier в de Здравствуйте ne se dit pas.', lines: [1] },
      { title: '', tip: 'ignored without a title', lines: [2] },
    ],
  });

  it('one call: the prompt, then each phrase followed by its take; the cost is recorded once, as a mission report', async () => {
    const sent: ChatCompletionRequest[] = [];
    const sink = new MemoryAiRequestSink();
    const judge = new LlmPronunciationJudge({ client: { chatCompletions: async (req) => (sent.push(req), answer(report)) }, sink });
    const result = await judge.report(reportInput, { enrollmentId: 'e-1' });
    expect(sent).toHaveLength(1);
    const parts = sent[0]!.messages[0]!.content as readonly { type: string; text?: string; input_audio?: { data: string } }[];
    expect(parts.map((p) => p.type)).toEqual(['text', 'text', 'input_audio', 'text', 'input_audio', 'text', 'input_audio']);
    expect(parts[1]!.text).toBe('Recording 1: the phrase "Здравствуйте!".');
    expect(parts[6]!.input_audio!.data).toBe('UklGAw==');
    expect(sink.records).toHaveLength(1);
    expect(sink.records[0]).toMatchObject({ task: 'pronunciation_feedback', success: true, redactedLog: { method: 'ai_listening', mode: 'mission_report', takes: 3 } });

    // In the order of the takes, whatever order the model answered in.
    expect(result.lines.map((l) => [l.score, l.band])).toEqual([
      [64, 'clear_accent'],
      [92, 'native_like'],
      [58, 'clear_accent'],
    ]);
    expect(result.lines[1]!.words[0]!.tip).toBeNull();
    expect(result.score).toBe(71);
    expect(result.strengths).toEqual(['Le rythme de « Как у вас дела? »', 'Le р roulé']);
    // Focus lines become take positions (0-based), deduplicated, out-of-range numbers dropped; an item without a title is dropped.
    expect(result.focus).toEqual([
      { title: 'Les o non accentués', tip: 'Un o hors de l’accent se dit « a ».', takes: [2] },
      { title: 'Les lettres muettes', tip: 'Le premier в de Здравствуйте ne se dit pas.', takes: [0] },
    ]);
  });

  it('the prompt asks for IPA before comparing, for every recording, then strengths and focus in the learner\'s language', () => {
    const prompt = reportPrompt({ varietyName: 'Russian', sourceLanguage: 'fr', count: 3 });
    expect(prompt).toContain('Below are 3 recordings');
    expect(prompt).toContain('as if you did not know the target');
    expect(prompt.indexOf('"heardIpa"')).toBeGreaterThan(prompt.indexOf('"targetIpa"'));
    expect(prompt).toContain('"strengths"');
    expect(prompt).toContain('"focus"');
    expect(prompt).toContain('in French, simply, for a beginner');
  });

  it('a report that misses a recording, repeats one or is not JSON is no report (never completed by guesswork)', async () => {
    expect(parseReport(report, 3)).not.toBeNull();
    expect(parseReport(report, 4)).toBeNull();
    expect(parseReport(JSON.stringify({ lines: [lines[0], lines[0], lines[1]] }), 3)).toBeNull();
    expect(parseReport('I could not hear it.', 3)).toBeNull();
    const sink = new MemoryAiRequestSink();
    const judge = new LlmPronunciationJudge({ client: { chatCompletions: async () => answer(JSON.stringify({ lines: lines.slice(0, 2) })) }, sink });
    await expect(judge.report(reportInput)).rejects.toBeInstanceOf(PronunciationJudgeError);
    expect(sink.records[0]).toMatchObject({ success: false, errorCode: 'invalid_output' });
  });

  it('1 to 12 takes', async () => {
    const judge = new LlmPronunciationJudge({ client: { chatCompletions: async () => answer(report) } });
    await expect(judge.report({ ...reportInput, takes: [] })).rejects.toBeInstanceOf(PronunciationJudgeError);
    await expect(judge.report({ ...reportInput, takes: Array.from({ length: PRONUNCIATION_REPORT_MAX_TAKES + 1 }, (_, i) => take('Да', i)) })).rejects.toBeInstanceOf(PronunciationJudgeError);
  });
});
