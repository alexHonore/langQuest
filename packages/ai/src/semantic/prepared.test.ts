import { describe, it, expect } from 'vitest';
import { CharacterAgent } from '../conversation/character-agent';
import { conversationContext, ctxFor, FakeReasoner, persona } from '../test-support/fakes';
import { preparedAnswer, preparedHelp } from './course-bank';
import { MeaningMatcher, scoreMeaningDeterministic } from './meaning';
import bank from './course-answers.json';

describe('prepared learner checks', () => {
  it('every prepared variant has a whole-line, variety-specific lookup', () => {
    let count = 0;
    for (const [key, variants] of Object.entries(bank.accept)) {
      const [variety, reference] = key.split('|');
      for (const variant of variants) {
        expect(preparedAnswer(variety!, reference!, variant)).toBe(true);
        expect(preparedAnswer(variety!, reference!, variant + ' 729')).toBe(false);
        count++;
      }
    }
    expect(count).toBeGreaterThan(300);
    expect(preparedAnswer('es-ES', 'La cuenta, por favor.', '¿Me da la cuenta, por favor?')).toBe(
      false,
    );
  });
  it('recognizes scripted answers with no model and preserves the actual intent', async () => {
    const reasoner = new FakeReasoner();
    const matcher = new MeaningMatcher({ reasoner });
    for (const [track, text, utterance] of [
      ['russian', 'Счёт, пожалуйста.', 'Можно счет?'],
      ['romanian', 'Aș vrea o cafea, vă rog.', 'Îmi dați o cafea, vă rog?'],
      ['english', 'Could I get the bill, please?', 'Check please'],
      ['spanish-latin-american', 'La cuenta, por favor.', '¿Me trae la cuenta?'],
      ['french', 'Comment allez-vous ?', 'Comment vous allez ?'],
    ] as const) {
      const result = await matcher.score({
        language: ctxFor(track),
        references: [{ text, intentId: 'real-id' }],
        utterance,
      });
      expect(result).toMatchObject({
        matched: true,
        method: 'deterministic',
        matchedIntentIds: ['real-id'],
      });
    }
    expect(reasoner.calls).toHaveLength(0);
  });
  it('opposites, negations and known substitutions cannot pass from overlapping words', async () => {
    const reasoner = new FakeReasoner();
    const matcher = new MeaningMatcher({ reasoner });
    for (const [track, text, utterance] of [
      ['english', 'I can come tomorrow.', "I can't come tomorrow."],
      ['english', 'Please turn left here.', 'Please turn right here.'],
      ['english', 'I would like two coffees please', 'I would like three coffees please'],
      ['russian', 'Кофе с молоком', 'Кофе без молоком'],
      ['romanian', 'Aș vrea două cafele, vă rog.', 'Aș vrea trei cafele, vă rog.'],
      ['french', 'Je voudrais un café.', 'Je voudrais un thé.'],
      ['spanish-spain', 'Con azúcar', 'Sin azúcar'],
    ] as const) {
      expect(
        await matcher.score({ language: ctxFor(track), references: [{ text }], utterance }),
      ).toMatchObject({ matched: false, method: 'deterministic' });
    }
    expect(reasoner.calls).toHaveLength(0);
    for (const [text, answer] of [
      ['I need a coat', 'I need a goat'],
      ['Thank you', 'Please'],
      ['I love you', 'You love I'],
      ['I have 40 dollars', 'I have 41 dollars'],
    ] as const)
      expect(scoreMeaningDeterministic(answer, [{ text }], 'en').matched).toBe(false);
  });
  it('asks for a check when a condition is missing and does not grade a weak verdict', async () => {
    const reasoner = new FakeReasoner().on('meaning_assessment', {
      matched: true,
      confidence: 0.51,
    });
    const matcher = new MeaningMatcher({ reasoner });
    for (const [text, utterance] of [
      ['I need two tickets for tonight', 'I need tickets for tonight'],
      ['Turn left at the station', 'Turn at the station'],
    ] as const) {
      const result = await matcher.score({
        language: ctxFor('english'),
        references: [{ text, intentId: 'real-id' }],
        utterance,
      });
      expect(result).toMatchObject({
        matched: false,
        needsClarification: true,
        matchedIntentIds: [],
      });
    }
    expect(reasoner.calls).toHaveLength(2);
  });
  it('keeps weak recognition and unfamiliar replies out of the shortcut', async () => {
    const reasoner = new FakeReasoner().on('meaning_assessment', {
      matched: true,
      confidence: 0.98,
      matchedIntentIds: ['incorrect-id'],
    });
    const matcher = new MeaningMatcher({ reasoner });
    const input = {
      language: ctxFor('english'),
      references: [{ text: 'Could I get the bill, please?', intentId: 'bill' }],
    };
    expect(
      await matcher.score({ ...input, utterance: 'Check please', utteranceConfidence: 0.1 }),
    ).toMatchObject({ matched: false, needsClarification: true });
    expect(reasoner.calls).toHaveLength(0);
    expect(
      await matcher.score({
        ...input,
        utterance: input.references[0]!.text,
        utteranceConfidence: 0.1,
      }),
    ).toMatchObject({ matched: false, needsClarification: true });
    const result = await matcher.score({ ...input, utterance: 'May we settle up?' });
    expect(result).toMatchObject({ matched: true, matchedIntentIds: ['bill'], method: 'llm' });
    expect(reasoner.calls).toHaveLength(1);
  });
});

describe('scripted help', () => {
  it('reuses an exact published exchange without crossing a language or a mission boundary', async () => {
    const context = {
      ...conversationContext('romanian', 'en'),
      missionId: 'e5b1c90a-979a-5a85-8a28-ca7a3fb69cbe',
    };
    const lastCharacterText = 'Bună seara! Aveți rezervare?';
    const reasoner = new FakeReasoner();
    const agent = new CharacterAgent({ reasoner });
    const answer = (command: 'meaning' | 'translate' | 'hint') =>
      agent.respond({
        context,
        persona,
        learnerInput: { kind: 'command', command },
        lastCharacterText,
      });
    expect((await answer('translate')).turn.sourceGloss).toBe(
      'Good evening! Do you have a reservation?',
    );
    expect((await answer('meaning')).turn.sourceGloss).toContain('polite');
    const hint = await answer('hint');
    expect(hint.preparedSpeech).toBe(true);
    expect(hint.turn.text).toBe('O masă pentru două persoane, vă rog.');
    expect(reasoner.calls).toHaveLength(0);
    expect(preparedHelp({ ...context, missionId: null }, lastCharacterText, 'hint')).toBeNull();
    expect(preparedHelp(context, 'Bună seara! Aveți rezervare mâine?', 'translate')).toBeNull();
    expect(preparedHelp(context, lastCharacterText, 'example')).toBeNull();
    expect(
      preparedHelp({ ...context, language: ctxFor('russian', 'en') }, lastCharacterText, 'meaning'),
    ).toBeNull();
  });
});
