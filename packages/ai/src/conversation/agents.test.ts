import { describe, expect, it } from 'vitest';
import { EvaluatorOutputSchema, type TextReasoner } from '@langquest/contracts';
import { MemoryQualityIncidentSink, LanguageGuard } from '../prompts/language-guard';
import { FakeReasoner, SESSION_ID, conversationContext, persona } from '../test-support/fakes';
import { CharacterAgent } from './character-agent';
import { Evaluator, toSkillKey } from './evaluator';
import { SessionSummariser, fallbackTurnSummary } from './summariser';

const gen = (text: string, extra: Record<string, unknown> = {}) => ({ text, transliteration: null, sourceGloss: 'Bonjour, ça va ?', expression: 'greeting', respondsToCommand: null, tentativeObjectiveIds: [], endsConversation: false, ...extra });

describe('CharacterAgent', () => {
  it('generates an in-dialect turn with compact context and source-language coaching instruction', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen('صباح الخير! واش بغيتي قهوة؟'));
    const agent = new CharacterAgent({ reasoner, guard: new LanguageGuard() });
    const res = await agent.respond({ context: conversationContext('arabic-moroccan', 'fr'), persona, learnerInput: { kind: 'text', text: 'سلام' }, lastCharacterText: null });
    expect(res.turn.text).toBe('صباح الخير! واش بغيتي قهوة؟');
    expect(res.turn.characterId).toBe(persona.id);
    expect(res.usedRecoveryLine).toBe(false);
    expect(res.guard?.ok).toBe(true);
    const call = reasoner.calls[0]!;
    expect(call.task).toBe('character_dialogue');
    expect(call.prompt.system).toMatch(/NEVER answer in Modern Standard Arabic/);
    expect(call.prompt.system).toMatch(/French \(Français, code fr\)/);
    expect(call.prompt.user).toContain('numbers.prices');
    expect(call.prompt.user).toContain('Learner just said: """سلام"""');
    expect(call.prompt.user.length).toBeLessThan(2500);
  });

  it('re-prompts once when the guard rejects MSA for a Darija course, then falls back to the recovery line + incident', async () => {
    const incidents = new MemoryQualityIncidentSink();
    const msa = 'هل تريد أن تشرب القهوة؟ ماذا تفضل؟ لماذا لا؟';
    const reasoner = new FakeReasoner().on('character_dialogue', gen(msa)).on('character_dialogue', gen(msa));
    const agent = new CharacterAgent({ reasoner, guard: new LanguageGuard({ incidents }) });
    const res = await agent.respond({ context: conversationContext('arabic-moroccan'), persona, learnerInput: { kind: 'text', text: 'سلام' }, lastCharacterText: null });
    expect(reasoner.calls).toHaveLength(2);
    expect(reasoner.calls[1]?.prompt.user).toMatch(/rejected by the language guard/);
    expect(res.usedRecoveryLine).toBe(true);
    expect(res.turn.text).toBe('سمح ليا، ماسمعتكش مزيان. عاود عافاك؟');
    expect(res.turn.expression).toBe('confusion');
    expect(incidents.incidents.length).toBeGreaterThanOrEqual(2);
    expect(incidents.incidents[0]).toMatchObject({ kind: 'wrong_variety', varietyId: 'ary', task: 'character_dialogue' });
  });

  it('accepts the repaired second attempt', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen('Je voudrais un café, s’il vous plaît.')).on('character_dialogue', gen('Bonjou! Kijan ou ye jodi a? Ou vle yon kafe?'));
    const agent = new CharacterAgent({ reasoner });
    const res = await agent.respond({ context: conversationContext('haitian-creole', 'fr'), persona: { ...persona, name: 'Mari', region: 'Port-au-Prince' }, learnerInput: null, lastCharacterText: null });
    expect(res.turn.text).toMatch(/^Bonjou/);
    expect(res.usedRecoveryLine).toBe(false);
  });

  it('handles slower/repeat without an LLM call and marks the playback rate', async () => {
    const reasoner = new FakeReasoner();
    const agent = new CharacterAgent({ reasoner });
    const slower = await agent.respond({ context: conversationContext('french'), persona, learnerInput: { kind: 'command', command: 'slower' }, lastCharacterText: 'Bonjour, vous désirez ?' });
    expect(slower.turn.text).toBe('Bonjour, vous désirez ?');
    expect(slower.turn.respondsToCommand).toBe('slower');
    expect(slower.playbackRate).toBe(0.75);
    const repeat = await agent.respond({ context: conversationContext('french'), persona, learnerInput: { kind: 'command', command: 'repeat' }, lastCharacterText: null });
    expect(repeat.usedRecoveryLine).toBe(true);
    expect(reasoner.calls).toHaveLength(0);
  });

  it('answers translate / meaning / example / hint through source_explanation in the source language', async () => {
    const reasoner = new FakeReasoner()
      .on('source_explanation', { explanation: 'Elle demande si tu veux un café.', example: null })
      .on('source_explanation', { explanation: 'Tu pourrais dire :', example: { target: 'بغيت واحد القهوة عافاك', transliteration: 'bghit wa7ed l9ahwa 3afak', gloss: 'Je voudrais un café, s’il te plaît' } });
    const agent = new CharacterAgent({ reasoner });
    const ctx = conversationContext('arabic-moroccan', 'fr');
    const tr = await agent.respond({ context: ctx, persona, learnerInput: { kind: 'command', command: 'translate' }, lastCharacterText: 'واش بغيتي قهوة؟' });
    expect(tr.turn.text).toBe('واش بغيتي قهوة؟');
    expect(tr.turn.sourceGloss).toBe('Elle demande si tu veux un café.');
    expect(tr.turn.respondsToCommand).toBe('translate');
    expect(reasoner.calls[0]?.prompt.system).toMatch(/MUST be written in French/);
    const hint = await agent.respond({ context: ctx, persona, learnerInput: { kind: 'command', command: 'hint' }, lastCharacterText: 'واش بغيتي قهوة؟' });
    expect(hint.turn.text).toBe('بغيت واحد القهوة عافاك');
    expect(hint.turn.transliteration).toBe('bghit wa7ed l9ahwa 3afak');
    expect(hint.turn.respondsToCommand).toBe('hint');
  });

  it('never shows a help sentence the learner cannot read: the translation of the suggested line stands in', async () => {
    // The first reply is the model's own, word for word, from the trial with a learner's lines in the prompt.
    const reasoner = new FakeReasoner()
      .on('source_explanation', { explanation: 'Вы справляетесь отлично, продолжайте в том же духе !', example: { target: 'Всё хорошо, спасибо. А вы где живёте?', transliteration: 'vsyo khorosho, spasibo. A vy gde zhivyotye?', gloss: 'Ça va bien, merci. Et vous, où habitez-vous ?' } })
      .on('source_explanation', { explanation: 'Она спрашивает, как у вас дела.', example: null })
      .on('source_explanation', { explanation: 'Скажите так:', example: { target: 'Всё хорошо, спасибо.', transliteration: null, gloss: 'Всё хорошо, спасибо.' } })
      .on('source_explanation', { explanation: 'Reprenez « Всё хорошо, спасибо. » et ajoutez « А у вас? ».', example: { target: 'Всё хорошо, спасибо. А у вас?', transliteration: null, gloss: 'Ça va bien, merci. Et vous ?' } });
    const agent = new CharacterAgent({ reasoner });
    const ctx = conversationContext('russian', 'fr');
    const ask = (command: 'hint' | 'translate') => agent.respond({ context: ctx, persona, learnerInput: { kind: 'command', command }, lastCharacterText: 'Очень приятно! Как у вас дела?' });
    const hint = await ask('hint');
    expect(hint.turn.text).toBe('Всё хорошо, спасибо. А вы где живёте?');
    expect(hint.turn.sourceGloss).toBe('Ça va bien, merci. Et vous, où habitez-vous ?');
    // Nothing readable to put in its place: no help sentence, and the line itself is still given.
    const translate = await ask('translate');
    expect(translate.turn.text).toBe('Очень приятно! Как у вас дела?');
    expect(translate.turn.sourceGloss).toBeNull();
    expect((await ask('hint')).turn.sourceGloss).toBeNull();
    // The suggested line was refused (not in the course's own letters), so the character's line is shown: the
    // translation of the refused line is not put under it.
    const refused = new CharacterAgent({ reasoner: new FakeReasoner().on('source_explanation', { explanation: 'Скажите так:', example: { target: 'Vsyo khorosho, spasibo.', transliteration: null, gloss: 'Ça va bien, merci.' } }) });
    const kept = await refused.respond({ context: ctx, persona, learnerInput: { kind: 'command', command: 'hint' }, lastCharacterText: 'Очень приятно! Как у вас дела?' });
    expect(kept.turn.text).toBe('Очень приятно! Как у вас дела?');
    expect(kept.turn.sourceGloss).toBeNull();
    // A sentence in the learner's language that quotes the course language is theirs to read.
    expect((await ask('hint')).turn.sourceGloss).toBe('Reprenez « Всё хорошо, спасибо. » et ajoutez « А у вас? ».');
    // A learner who reads Cyrillic gets Cyrillic help as before.
    const russianSpeaker = new CharacterAgent({ reasoner: new FakeReasoner().on('source_explanation', { explanation: 'Она спрашивает, сколько это стоит.', example: null }) });
    const res = await russianSpeaker.respond({ context: conversationContext('spanish-spain', 'ru'), persona, learnerInput: { kind: 'command', command: 'translate' }, lastCharacterText: '¿Cuánto es?' });
    expect(res.turn.sourceGloss).toBe('Она спрашивает, сколько это стоит.');
  });

  it('skip moves the scene forward and audio turns without transcripts are rejected', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen('Vale, pasemos a otra cosa. ¿Qué tomas?', { respondsToCommand: null }));
    const agent = new CharacterAgent({ reasoner });
    const skip = await agent.respond({ context: conversationContext('spanish-spain', 'en'), persona, learnerInput: { kind: 'command', command: 'skip' }, lastCharacterText: '¿Cuánto es?' });
    expect(skip.turn.respondsToCommand).toBe('skip');
    expect(reasoner.calls[0]?.prompt.user).toMatch(/skip the current objective/);
    await expect(agent.respond({ context: conversationContext('french'), persona, learnerInput: { kind: 'audio', assetId: '55555555-5555-4555-8555-555555555555', durationMs: 1000, transcriptHint: null }, lastCharacterText: null })).rejects.toThrow(/transcribed/);
  });
});

describe('CharacterAgent: the line before the whole reply', () => {
  const ctx = conversationContext('russian', 'fr');
  const said = { kind: 'text' as const, text: 'Привет!' };
  // Good Russian the local rules cannot be sure of (too few of their marker words): the model checker is asked.
  const unsure = 'Я живу в Москве. А вы?';
  // Good Russian the local rules are sure of: nobody else is asked.
  const sure = 'Меня зовут Маша. Очень приятно! А где вы живёте?';
  const passes = { isTargetVariety: true, detectedVariety: 'ru', confidence: 0.95, reason: 'Russian' };
  const fails = { isTargetVariety: false, detectedVariety: 'uk', confidence: 0.9, reason: 'Ukrainian' };
  const listen = () => {
    const heard: string[] = [];
    return { heard, onDraft: (text: string) => void heard.push(`draft:${text}`), onLine: (text: string) => void heard.push(`line:${text}`) };
  };

  it('asks for a reply without hidden thinking, and for a hint too', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen(sure)).on('source_explanation', { explanation: 'Elle demande où vous habitez.', example: null });
    const agent = new CharacterAgent({ reasoner });
    await agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null });
    await agent.respond({ context: ctx, persona, learnerInput: { kind: 'command', command: 'meaning' }, lastCharacterText: 'Совсем другое предложение, которого нет в курсе.' });
    expect(reasoner.calls.map((c) => [c.task, c.options?.reasoningEffort])).toEqual([['character_dialogue', 'none'], ['source_explanation', 'none']]);
    // Nobody listens for the line: the reply is asked whole, as before.
    expect(reasoner.calls[0]?.options?.onPartialText).toBeUndefined();
  });

  it('hands over the line while the rest of the reply is still being written', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen(sure));
    const agent = new CharacterAgent({ reasoner });
    const { heard, onDraft, onLine } = listen();
    let piecesAfterLine = 0;
    reasoner.pause = async () => {
      if (heard.some((h) => h.startsWith('line:'))) piecesAfterLine += 1;
    };
    const res = await agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine });
    expect(heard).toEqual([`draft:${sure}`, `line:${sure}`]);
    expect(piecesAfterLine).toBeGreaterThan(1);
    expect(res.turn.text).toBe(sure);
    expect(res.guard?.ok).toBe(true);
  });

  it('sends the line to the language checker while the model is still writing, and asks it only once', async () => {
    const timeline: string[] = [];
    const reasoner = new FakeReasoner()
      .on('character_dialogue', gen(unsure))
      .on('language_quality_check', () => {
        timeline.push('checker asked');
        return passes;
      });
    reasoner.pause = async () => void timeline.push('piece');
    const agent = new CharacterAgent({ reasoner, guard: new LanguageGuard({ reasoner }) });
    const { heard, onDraft, onLine } = listen();
    const res = await agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine });
    expect(reasoner.calls.map((c) => c.task)).toEqual(['character_dialogue', 'language_quality_check']);
    expect(timeline.indexOf('checker asked')).toBeGreaterThan(-1);
    expect(timeline.indexOf('checker asked')).toBeLessThan(timeline.lastIndexOf('piece'));
    expect(heard).toEqual([`draft:${unsure}`, `line:${unsure}`]);
    expect(res.guard).toMatchObject({ ok: true, verifiedByLlm: true });
    expect(res.turn.text).toBe(unsure);
  });

  it('a reply the model had to write twice (its first request was cut): each line is announced once, in order, and the turn is the second', async () => {
    const other = 'Я из Москвы. А вы откуда? Очень приятно!';
    const reasoner = new FakeReasoner().on('character_dialogue', gen(sure)).on('language_quality_check', passes);
    reasoner.cutFirst = gen(other);
    const agent = new CharacterAgent({ reasoner, guard: new LanguageGuard({ reasoner }) });
    const { heard, onDraft, onLine } = listen();
    const res = await agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine });
    // The first line passed the same checks as any other before it was announced; the second takes its place.
    expect(heard).toEqual([`draft:${other}`, `line:${other}`, `draft:${sure}`, `line:${sure}`]);
    expect(res.turn.text).toBe(sure);
    expect(res.guard?.ok).toBe(true);
    expect(reasoner.calls.filter((c) => c.task === 'character_dialogue')).toHaveLength(1);
  });

  it('a reply written twice with the same line: the line is announced once and checked once', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen(unsure)).on('language_quality_check', passes);
    reasoner.cutFirst = gen(unsure);
    const agent = new CharacterAgent({ reasoner, guard: new LanguageGuard({ reasoner }) });
    const { heard, onDraft, onLine } = listen();
    const res = await agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine });
    expect(heard).toEqual([`draft:${unsure}`, `line:${unsure}`]);
    expect(reasoner.calls.map((c) => c.task)).toEqual(['character_dialogue', 'language_quality_check']);
    expect(res.turn.text).toBe(unsure);
  });

  it('never announces a line the local rules reject: the reply is written again, and that one is announced', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen('Privet! Kak dela? Ya zhivu v Moskve.')).on('character_dialogue', gen(sure));
    const agent = new CharacterAgent({ reasoner });
    const { heard, onDraft, onLine } = listen();
    const res = await agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine });
    expect(reasoner.calls).toHaveLength(2);
    expect(heard).toEqual([`draft:${sure}`, `line:${sure}`]);
    expect(res.turn.text).toBe(sure);
  });

  it('a line the checker refuses is never announced as a line; the second attempt is', async () => {
    const incidents = new MemoryQualityIncidentSink();
    const verdicts = [fails, passes];
    const reasoner = new FakeReasoner()
      .on('character_dialogue', gen('Я живу у Москві. А ви?'))
      .on('character_dialogue', gen(unsure))
      .on('language_quality_check', () => verdicts.shift());
    const agent = new CharacterAgent({ reasoner, guard: new LanguageGuard({ reasoner, incidents }) });
    const { heard, onDraft, onLine } = listen();
    const res = await agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine });
    // The first line was a draft (the voice may have started on it), never a line a learner sees.
    expect(heard).toEqual(['draft:Я живу у Москві. А ви?', `draft:${unsure}`, `line:${unsure}`]);
    expect(res.turn.text).toBe(unsure);
    // One check per line, and one incident for the refused one: the same as without the early reading.
    expect(reasoner.calls.filter((c) => c.task === 'language_quality_check')).toHaveLength(2);
    expect(incidents.incidents).toHaveLength(1);
    expect(reasoner.calls[2]?.prompt.user).toMatch(/rejected by the language guard/);
  });

  it('announces no line when both attempts fail: the recovery line comes with the turn', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen(unsure)).on('language_quality_check', fails);
    const agent = new CharacterAgent({ reasoner, guard: new LanguageGuard({ reasoner }) });
    const { heard, onDraft, onLine } = listen();
    const res = await agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine });
    expect(res.usedRecoveryLine).toBe(true);
    expect(heard.filter((h) => h.startsWith('line:'))).toEqual([]);
  });

  it('gives the same turn as without listeners, whatever the size of the pieces', async () => {
    const plain = await new CharacterAgent({ reasoner: new FakeReasoner().on('character_dialogue', gen(sure, { transliteration: 'Menya zovut Masha.' })) }).respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null });
    for (const pieces of [1, 3, 40, 400]) {
      const reasoner = new FakeReasoner().on('character_dialogue', gen(sure, { transliteration: 'Menya zovut Masha.' }));
      reasoner.pieces = pieces;
      const { heard, onDraft, onLine } = listen();
      const res = await new CharacterAgent({ reasoner }).respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine });
      expect({ ...res.turn, turnId: '', latencyMs: 0 }).toEqual({ ...plain.turn, turnId: '', latencyMs: 0 });
      expect(heard, `${pieces} pieces`).toEqual([`draft:${sure}`, `line:${sure}`]);
    }
  });

  it('stays silent for a replayed line and for help: only a generated reply has a line to announce', async () => {
    const reasoner = new FakeReasoner().on('source_explanation', { explanation: 'Elle demande où vous habitez.', example: { target: 'Я живу в Париже.', transliteration: null, gloss: 'J’habite à Paris.' } });
    const agent = new CharacterAgent({ reasoner });
    const { heard, onDraft, onLine } = listen();
    await agent.respond({ context: ctx, persona, learnerInput: { kind: 'command', command: 'repeat' }, lastCharacterText: sure, onDraft, onLine });
    await agent.respond({ context: ctx, persona, learnerInput: { kind: 'command', command: 'hint' }, lastCharacterText: 'Совсем другое предложение, которого нет в курсе.', onDraft, onLine });
    expect(heard).toEqual([]);
  });

  it('announces nothing once the attempt has failed, even when the checker answers afterwards', async () => {
    let release: () => void = () => {};
    const gate = new Promise<void>((resolve) => {
      release = resolve;
    });
    // The reply's line is fine but the rest breaks the schema, so the reasoner rejects; the checker is still busy.
    const reasoner = new FakeReasoner().on('character_dialogue', gen(unsure, { expression: 'not-an-expression' }));
    const slowChecker: TextReasoner = { generateStructured: async () => (await gate, passes) as never };
    const agent = new CharacterAgent({ reasoner, guard: new LanguageGuard({ reasoner: slowChecker }) });
    const { heard, onDraft, onLine } = listen();
    await expect(agent.respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, onDraft, onLine })).rejects.toThrow();
    release();
    await new Promise((resolve) => setTimeout(resolve, 0));
    expect(heard).toEqual([`draft:${unsure}`]);
  });

  it('announces nothing after the learner has interrupted', async () => {
    const controller = new AbortController();
    const reasoner = new FakeReasoner().on('character_dialogue', gen(sure));
    reasoner.pieces = 400;
    reasoner.pause = async () => controller.abort();
    const { heard, onDraft, onLine } = listen();
    await expect(new CharacterAgent({ reasoner }).respond({ context: ctx, persona, learnerInput: said, lastCharacterText: null, signal: controller.signal, onDraft, onLine })).rejects.toThrow();
    expect(heard).toEqual([]);
  });

  it('a listener that fails does not fail the reply', async () => {
    const reasoner = new FakeReasoner().on('character_dialogue', gen(sure));
    const res = await new CharacterAgent({ reasoner }).respond({
      context: ctx, persona, learnerInput: said, lastCharacterText: null,
      onDraft: () => { throw new Error('voice failed to start'); },
      onLine: () => { throw new Error('screen failed'); },
    });
    expect(res.turn.text).toBe(sure);
  });
});

describe('Evaluator', () => {
  const raw = {
    objectivesCompleted: ['greet', 'nonexistent'],
    skillsExercised: ['Greetings Basic', 'ordering.cafe', '???'],
    observations: [
      { skillKey: 'greetings.basic', observationType: 'semantic_success', autonomy: 'unaided', hintsUsed: 0, outcome: 'success', uncertainty: 0.1, note: 'Greeted naturally; mail me at a@b.co' },
      { skillKey: 'ordering.cafe', observationType: 'spoken_production', autonomy: 'hinted', hintsUsed: 1, outcome: 'fail', uncertainty: 0.3, note: null },
    ],
    priorityCorrections: [
      { skillKey: 'ordering.cafe', learnerUtterance: 'أريد قهوة', suggestedUtterance: 'بغيت قهوة', explanation: 'En Darija on dit « bghit », pas « ouridou ».', category: 'vocabulary' },
      { skillKey: null, learnerUtterance: 'x', suggestedUtterance: 'y', explanation: 'z', category: 'register' },
    ],
    summary: 'Commande réussie. Appelle-moi au 06 12 34 56 78.',
    reviewTriggers: ['ordering.cafe'],
    relationshipMemoryUpdate: 'Likes cardamom coffee.',
    confidence: 0.8,
  };

  it('produces a valid EvaluatorOutput with provenance, sanitised keys, PII redaction and ≤2 corrections', async () => {
    const reasoner = new FakeReasoner().on('learner_evaluation', raw);
    const evaluator = new Evaluator({ reasoner });
    const ctx = conversationContext('arabic-moroccan', 'fr');
    const out = await evaluator.evaluate({ context: ctx, transcriptWindow: [{ role: 'character', text: 'واش بغيتي قهوة؟' }, { role: 'learner', text: 'أريد قهوة', confidence: 0.9 }], conversationSessionId: SESSION_ID });
    expect(() => EvaluatorOutputSchema.parse(out)).not.toThrow();
    expect(out.objectivesCompleted).toEqual(['greet']);
    expect(out.skillsExercised).toEqual(['greetings_basic', 'ordering.cafe']);
    expect(out.observations[0]).toMatchObject({ skillKey: 'greetings.basic', conversationSessionId: SESSION_ID, scenarioId: SESSION_ID, utteranceConfidence: 0.9, note: 'Greeted naturally; mail me at [email]' });
    expect(out.priorityCorrections).toHaveLength(2);
    expect(out.summary).toContain('[number]');
    expect(reasoner.calls[0]?.prompt.system).toMatch(/at most TWO priority corrections/i);
    const rows = evaluator.toSkillObservations(out, ctx.language.enrollmentId);
    expect(rows[0]).toMatchObject({ enrollmentId: ctx.language.enrollmentId, scorerKind: 'llm_evaluator', scorerVersion: evaluator.scorerVersion });
  });

  it('never penalises a low-confidence transcript (§15)', () => {
    const evaluator = new Evaluator({ reasoner: new FakeReasoner() });
    const out = evaluator.finalize(raw as never, { context: conversationContext('french'), transcriptWindow: [{ role: 'learner', text: 'mumble', confidence: 0.2 }], conversationSessionId: SESSION_ID });
    expect(out.observations[1]).toMatchObject({ outcome: 'unclear', uncertainty: 0.7 });
  });

  it('normalises skill keys', () => {
    expect(toSkillKey('Greetings Basic')).toBe('greetings_basic');
    expect(toSkillKey('ordering.cafe')).toBe('ordering.cafe');
    expect(toSkillKey('--')).toBeNull();
  });
});

describe('SessionSummariser', () => {
  it('returns sanitised, length-capped summaries and a deterministic fallback', async () => {
    const reasoner = new FakeReasoner().on('learner_evaluation', { turnSummary: 'Au café. '.repeat(200), persistedSummary: 'Bonne commande. Contact: a@b.co', relationshipMemoryUpdate: 'Call 0612345678' });
    const s = await new SessionSummariser(reasoner).summarise({ context: conversationContext('french'), previousTurnSummary: null, turns: [{ role: 'learner', text: 'bonjour' }] });
    expect(s.turnSummary.length).toBeLessThanOrEqual(2000);
    expect(s.persistedSummary).toBe('Bonne commande. Contact: [email]');
    expect(s.relationshipMemoryUpdate).toBe('Call [number]');
    expect(fallbackTurnSummary(null, [{ role: 'learner', text: 'bonjour' }, { role: 'character', text: 'salut 0612345678' }])).toBe('L: bonjour | C: salut [number]');
    const empty = await new SessionSummariser(reasoner).summarise({ context: conversationContext('french'), previousTurnSummary: 'x', turns: [] });
    expect(empty.turnSummary).toBe('x');
  });
});
