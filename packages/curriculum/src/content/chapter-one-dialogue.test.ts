import { describe, expect, it } from 'vitest';
import { CHAPTER_ONE_DIALOGUE_INPUTS, LIVE_CONVERSATION_TRACKS, chapterOneDialogueOf } from './authored/chapter-1-dialogue/index';
import { CHAPTER_ONE_MAX_TURNS, checkChapterOneDialogue, withChapterOneDialogue, type ChapterOneDialogueInput } from './chapter-one-dialogue';
import { CHAPTER_ONE_BASES, DRAFT_CHAPTERS } from './coverage';
import type { SeedChapter } from './types';

const baseOf = (track: string): SeedChapter => CHAPTER_ONE_BASES.find((c) => c.courseTrackId === track)!;
const draftOf = (track: string): SeedChapter => DRAFT_CHAPTERS.find((c) => c.courseTrackId === track && c.chapterIndex === 1)!;
const clone = (input: ChapterOneDialogueInput): ChapterOneDialogueInput => JSON.parse(JSON.stringify(input)) as ChapterOneDialogueInput;

const russian = CHAPTER_ONE_DIALOGUE_INPUTS.find((d) => d.track === 'russian')!;

/** Every course with a chapter 1 overlay: its own, or the one it shares. */
const OVERLAID = CHAPTER_ONE_BASES.flatMap((base) => {
  const input = chapterOneDialogueOf(base.courseTrackId);
  return input ? [[base.courseTrackId, input] as const] : [];
});

/** [input] with [change] applied to its mission of [blueprint]. */
function changed(blueprint: string, change: (mission: ChapterOneDialogueInput['missions'][number]) => void, input: ChapterOneDialogueInput = russian): ChapterOneDialogueInput {
  const copy = clone(input);
  change(copy.missions.find((m) => m.blueprint === blueprint)!);
  return copy;
}

describe('the conversations of chapter 1', () => {
  it('cover every overlay written', () => {
    expect(new Set(OVERLAID.map(([track]) => track))).toEqual(
      new Set([...CHAPTER_ONE_DIALOGUE_INPUTS.map((d) => d.track), ...(CHAPTER_ONE_DIALOGUE_INPUTS.some((d) => d.track === 'chinese-mandarin') ? ['chinese-simplified'] : [])]),
    );
  });

  it.each(OVERLAID)('%s passes every check against its chapter 1', (track, input) => {
    expect(checkChapterOneDialogue(input, baseOf(track))).toEqual([]);
  });

  it('keep every line each mission had, adding the character’s as unreviewed drafts, in the order written', () => {
    for (const [, input] of OVERLAID) {
      const before = baseOf(input.track);
      const after = withChapterOneDialogue(before, input);
      for (const [index, mission] of after.missions.entries()) {
        const was = before.missions[index]!;
        const dialogue = input.missions.find((m) => m.blueprint === mission.blueprintKey);
        expect(mission.key).toBe(was.key);
        expect(mission.expressions.slice(0, was.expressions.length).map((e) => e.key)).toEqual(was.expressions.map((e) => e.key));
        if (!dialogue) {
          expect(mission).toEqual(was);
          continue;
        }
        expect(mission.sceneOrder, `${input.track}/${mission.blueprintKey}`).toEqual(dialogue.order);
        expect(mission.expressions.slice(was.expressions.length).map((e) => [e.key, e.speaker, e.slotId, e.provenance, e.reviewStatus, e.nativeReviewed])).toEqual(
          (dialogue.lines ?? []).map((l) => [l.key, 'character', l.key, 'ai_draft', 'review_needed', false]),
        );
        for (const e of mission.expressions) {
          expect(e.targetText, `${input.track}/${mission.blueprintKey}/${e.key}`).toBeTruthy();
          for (const source of after.sourceLanguages) expect(e.meanings[source]?.meaning, `${input.track}/${e.key}/${source}`).toBeTruthy();
        }
      }
    }
  });

  it('reach the draft chapters only for the courses whose recordings are made', () => {
    for (const base of CHAPTER_ONE_BASES) {
      const live = LIVE_CONVERSATION_TRACKS.has(base.courseTrackId);
      expect(draftOf(base.courseTrackId), base.courseTrackId).toEqual(live ? withChapterOneDialogue(base, chapterOneDialogueOf(base.courseTrackId)) : base);
    }
  });

  it('leave the learner’s name blank where the course gave an example name', () => {
    const mission = withChapterOneDialogue(baseOf('russian'), russian).missions.find((m) => m.blueprintKey === 'greet_and_introduce')!;
    const myName = mission.expressions.find((e) => e.key === 'my_name')!;
    expect(myName.targetText).toBe('Меня зовут …');
    expect(myName.forms.map((f) => f.text)).toEqual(['Меня зовут …', 'Menya zovut …']);
    expect(myName.meanings.en?.meaning).toBe('My name is …');
    expect(myName.meanings.fr?.meaning).toBe("Je m'appelle …");
  });

  it('are shared by Chinese Simplified, whose chapter 1 is Mandarin’s', () => {
    const mandarin = chapterOneDialogueOf('chinese-mandarin');
    const simplified = chapterOneDialogueOf('chinese-simplified');
    expect(simplified?.track).toBe(mandarin ? 'chinese-simplified' : undefined);
    if (mandarin) expect(simplified?.missions).toEqual(mandarin.missions);
    expect(chapterOneDialogueOf('swahili')?.track ?? 'swahili').toBe('swahili');
  });
});

describe('the checks of a chapter 1 overlay', () => {
  const base = baseOf('russian');
  const problemsOf = (input: ChapterOneDialogueInput) => checkChapterOneDialogue(input, base);

  it('refuses an overlay for another course and a mission the chapter does not have', () => {
    expect(problemsOf({ ...clone(russian), track: 'swahili' })).toEqual(['track: the overlay is for swahili, the chapter is russian']);
    const unknown = clone(russian);
    unknown.missions.push({ ...clone(russian).missions[0]!, blueprint: 'rent_a_flat' });
    expect(problemsOf(unknown).join('\n')).toMatch(/rent_a_flat: the chapter has no such mission/);
    expect(() => withChapterOneDialogue(base, unknown)).toThrow(/has no mission rent_a_flat/);
  });

  it('refuses a new line said by the learner, in a slot, or reusing a key', () => {
    const problems = problemsOf(
      changed('cafe_order_drink', (m) => {
        m.lines![0]!.by = 'learner';
        m.lines![1]!.slot = 'bill';
        m.lines![2]!.key = 'thanks';
      }),
    ).join('\n');
    expect(problems).toMatch(/dima_hello: new lines are said by the character/);
    expect(problems).toMatch(/dima_coffee: new lines take "slot": "\+"/);
    expect(problems).toMatch(/thanks: the mission already has a line with this key/);
  });

  it('refuses a new line that would take a slot from the learner’s line', () => {
    const problems = problemsOf(
      changed('cafe_order_drink', (m) => {
        const line = m.lines!.find((l) => l.key === 'dima_bye')!;
        line.intent = 'thank';
        line.register = 'polite';
        line.difficulty = 0;
      }),
    );
    expect(problems.join('\n')).toMatch(/slot "thanks" would be filled by "dima_bye" instead of "thanks"/);
  });

  it('wants a conversation: every slot line, every new line, the learner speaking most, and answers to the character', () => {
    const missing = problemsOf(changed('market_ask_price', (m) => (m.order = m.order.filter((k) => k !== 'deal' && k !== 'valya_bye')))).join('\n');
    expect(missing).toMatch(/leaves out the slot line "deal"/);
    expect(missing).toMatch(/the new line "valya_bye" is not in the conversation/);
    const unknown = problemsOf(changed('market_ask_price', (m) => m.order.push('nobody'))).join('\n');
    expect(unknown).toMatch(/"nobody" in the order is neither a line of the mission nor a new line/);
    const long = problemsOf(changed('market_ask_price', (m) => m.order.push('ask_price_variant_8', 'offer_lower_price_variant_9', 'greeting'))).join('\n');
    expect(long).toMatch(new RegExp(`15 turns: keep it to ${CHAPTER_ONE_MAX_TURNS} at most`));
    expect(long).toMatch(/a line comes twice/);
    const chatty = problemsOf(
      changed('buy_ice_cream', (m) => {
        m.order = m.order.filter((k) => k !== 'okay' && k !== 'me_too');
      }),
    ).join('\n');
    expect(chatty).toMatch(/the character speaks more than the learner/);
    const uncued = problemsOf(
      changed('ask_directions', (m) => {
        m.order = ['excuse_me', 'where_is', 'repeat', 'slower', 'far', 'thanks', 'straight', 'turn', 'near', 'dmitry_again', 'dmitry_slowly', 'dmitry_bye'];
      }),
    ).join('\n');
    expect(uncued).toMatch(/at least 2 learner lines should answer a line of the character/);
  });

  it('leaves a blank only for the learner’s own name, in the text and every meaning', () => {
    const blankElsewhere = problemsOf(changed('meet_neighbour', (m) => (m.rewrite = { from: { text: 'Я из …', forms: { 'translit-latn': 'Ya iz …' } } }))).join('\n');
    expect(blankElsewhere).toMatch(/from \(rewrite\): the text has a placeholder/);
    const halfBlank = problemsOf(
      changed('greet_and_introduce', (m) => {
        m.rewrite!.my_name!.en = { m: 'My name is Anna.', n: null, l: null };
      }),
    ).join('\n');
    expect(halfBlank).toMatch(/leave it blank with "…" in the en meaning too/);
    const noLine = problemsOf(changed('greet_and_introduce', (m) => (m.rewrite = { your_names: { text: 'Как вас зовут?' } }))).join('\n');
    expect(noLine).toMatch(/your_names \(rewrite\): the mission has no line with this key/);
    const latinScheme = problemsOf(changed('greet_and_introduce', (m) => (m.rewrite = { goodbye: { forms: { pinyin: 'Do svidaniya.' } } }))).join('\n');
    expect(latinScheme).toMatch(/goodbye \(rewrite\): "pinyin" is not a transliteration of this course/);
  });

  it('wants new lines in the course’s script, with every transliteration and both meanings, and no line said twice', () => {
    const problems = problemsOf(
      changed('take_taxi', (m) => {
        const line = m.lines!.find((l) => l.key === 'sergei_meter')!;
        line.text = 'Ladno, ladno, vklyuchayu.';
        line.forms = {};
        delete line.fr;
        m.lines!.find((l) => l.key === 'sergei_change')!.text = 'У вас есть сдача?';
      }),
    ).join('\n');
    expect(problems).toMatch(/sergei_meter: the text is not written in Cyrl/);
    expect(problems).toMatch(/sergei_meter: missing the translit-latn form/);
    expect(problems).toMatch(/sergei_meter: missing the fr meaning/);
    expect(problems).toMatch(/sergei_change: says the same as "change"/);
    const scenes = problemsOf(changed('take_taxi', (m) => (m.scene = { en: 'x'.repeat(191) }))).join('\n');
    expect(scenes).toMatch(/take_taxi: en scene note longer than 190 characters/);
    expect(scenes).toMatch(/take_taxi: missing the fr scene note/);
  });
});
