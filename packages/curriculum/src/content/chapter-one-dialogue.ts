/**
 * Chapter 1 as conversations (`content/authored/chapter-1-dialogue/<track>.json`).
 *
 * Chapter 1 came from the content factory and the hand-written drafts with the learner's lines and only the few
 * character lines its blueprints have slots for. Its scenes were the learner speaking alone, with nobody answering.
 * An overlay gives each mission the character's side: what they say before and after the learner's lines, the order
 * of the scene (`sceneOrder`), and a scene note to match. It keeps every line the mission had: its key, text,
 * recording and the learner's progress on it.
 *
 * It may also rewrite a few existing lines (`rewrite`). Its main use is a learner introduction with an example name
 * ("Меня зовут Анна."): it becomes a blank the app fills with the learner's own first name ("Меня зовут …").
 *
 * New lines are drafts like the rest of the chapter: `ai_draft`, `review_needed`, never native-reviewed.
 * `checkChapterOneDialogue` holds an overlay to what the apps rely on, and `chapter-one-dialogue.test.ts` runs it on
 * every overlay.
 */
import { z } from 'zod';
import { CourseTrackIdSchema, KeySchema, buildLanguageContext, getCourseTrack, type CourseTrackId, type SourceLanguageCode } from '@langquest/contracts';
import { isIntentKey } from '../intents';
import { realise } from '../missions/realise';
import { findBlueprint } from '../missions/scenarios';
import { AUTHORED_LIMITS, AuthoredLineSchema, AuthoredMeaningSchema, authoredLineToSeed, linePhrasingProblems, type AuthoredSource } from './authored';
import { defineSeedChapter, seedExpressionsToCandidates, type SeedChapter, type SeedExpression } from './types';

/**
 * An existing line corrected: whichever of its text, transliterations, meanings and pronunciation tip is given (the
 * rest stays). A changed text gets a new recording; a changed transliteration or note keeps the one it has.
 */
export const ChapterOneRewriteSchema = z.object({
  text: z.string().min(1).optional(),
  forms: z.record(z.string(), z.string().min(1)).default({}),
  en: AuthoredMeaningSchema.optional(),
  fr: AuthoredMeaningSchema.optional(),
  ru: AuthoredMeaningSchema.optional(),
  pron: z.string().nullable().optional(),
});

export const ChapterOneDialogueSchema = z.object({
  track: CourseTrackIdSchema,
  /** What a native reviewer should look at first. */
  notes: z.array(z.string()).default([]),
  missions: z.array(
    z.object({
      blueprint: KeySchema,
      /** The scene, told to the learner before it starts (replaces the mission's note, which no longer matches). */
      scene: z.object({ en: z.string().min(1).optional(), fr: z.string().min(1).optional(), ru: z.string().min(1).optional() }),
      /** The conversation in speaking order: keys of the mission's lines and of [lines]. */
      order: z.array(KeySchema).min(4),
      /** What the character says that the mission did not have: `by: "character"`, `slot: "+"` (none where the mission had its conversation already). */
      lines: z.array(AuthoredLineSchema).default([]),
      /** Existing lines rewritten, by key. */
      rewrite: z.record(KeySchema, ChapterOneRewriteSchema).default({}),
    }),
  ),
});
export type ChapterOneDialogue = z.infer<typeof ChapterOneDialogueSchema>;
export type ChapterOneDialogueInput = z.input<typeof ChapterOneDialogueSchema>;

/** The longest conversation of a mission (chapter 1's directions take more turns than later chapters' 12). */
export const CHAPTER_ONE_MAX_TURNS = 14;

/** The overlay of a track that shares another's chapter 1 (Chinese Simplified ← Mandarin). */
export const chapterOneDialogueFor = (track: CourseTrackId, source: ChapterOneDialogueInput): ChapterOneDialogueInput => ({ ...source, track });

const normalize = (text: string): string =>
  text
    .toLowerCase()
    .replace(/[\p{P}\p{S}]+/gu, ' ')
    .replace(/\s+/g, ' ')
    .trim();

/** [chapter] with [input]'s conversations (unchanged when [input] is for another course). Throws when it does not apply. */
export function withChapterOneDialogue(chapter: SeedChapter, input: ChapterOneDialogueInput | undefined): SeedChapter {
  if (!input || input.track !== chapter.courseTrackId) return chapter;
  const overlay = ChapterOneDialogueSchema.parse(input);
  const track = getCourseTrack(chapter.courseTrackId);
  const sources = chapter.sourceLanguages;
  const byBlueprint = new Map(overlay.missions.map((m) => [m.blueprint, m]));
  const missions = chapter.missions.map((mission) => {
    const dialogue = byBlueprint.get(mission.blueprintKey);
    if (!dialogue) return mission;
    const expressions = mission.expressions.map((e): SeedExpression => {
      const rewrite = dialogue.rewrite[e.key];
      if (!rewrite) return e;
      const text = rewrite.text ?? e.targetText;
      const forms = e.forms.map((f) => (f.transliterationScheme === null ? { ...f, text: text ?? f.text } : { ...f, text: rewrite.forms[f.transliterationScheme] ?? f.text }));
      const meanings = { ...e.meanings };
      for (const source of sources) {
        const meaning = rewrite[source as AuthoredSource];
        if (meaning) meanings[source] = { meaning: meaning.m, contextNote: meaning.n, literalGloss: meaning.l };
      }
      return { ...e, targetText: text, forms, meanings, pronunciationNote: rewrite.pron === undefined ? e.pronunciationNote : rewrite.pron };
    });
    const added = dialogue.lines.map((line) => authoredLineToSeed(line, track, sources));
    const sceneNotes = Object.fromEntries(sources.flatMap((s) => (dialogue.scene[s as AuthoredSource] ? [[s, dialogue.scene[s as AuthoredSource]!]] : [])));
    return { ...mission, sceneNotes: { ...mission.sceneNotes, ...sceneNotes }, expressions: [...expressions, ...added], sceneOrder: dialogue.order };
  });
  const missing = overlay.missions.filter((m) => !chapter.missions.some((mission) => mission.blueprintKey === m.blueprint));
  if (missing.length > 0) throw new Error(`${chapter.key} has no mission ${missing.map((m) => m.blueprint).join(', ')}`);
  return defineSeedChapter({
    ...chapter,
    missions,
    notes: [...chapter.notes, `Conversations (what each character says, the order of each scene): AI-assisted draft, 2026-12; native review required.`, ...overlay.notes],
  });
}

/**
 * What is wrong with an overlay for [chapter], as sentences a writer can act on (empty: nothing). Checked: one entry
 * per mission of the chapter at most; new lines said by the character, outside the blueprint's slots, with valid
 * intents, keys that the mission does not use, the course's script and transliterations, and a meaning in each of the
 * chapter's source languages; rewrites of existing lines only (a learner's name may be left blank, nothing else);
 * and a conversation of every slot's line and every new line, with the character answered, the learner speaking
 * more than the character, and no two lines alike.
 */
export function checkChapterOneDialogue(input: unknown, chapter: SeedChapter): string[] {
  const parsed = ChapterOneDialogueSchema.safeParse(input);
  if (!parsed.success) return parsed.error.issues.map((i) => `${i.path.join('.')}: ${i.message}`);
  const overlay = parsed.data;
  const problems: string[] = [];
  const say = (where: string, what: string) => problems.push(`${where}: ${what}`);
  if (overlay.track !== chapter.courseTrackId) return [`track: the overlay is for ${overlay.track}, the chapter is ${chapter.courseTrackId}`];
  const track = getCourseTrack(overlay.track);
  const sources = chapter.sourceLanguages as SourceLanguageCode[];
  const seen = new Set<string>();

  for (const dialogue of overlay.missions) {
    const at = dialogue.blueprint;
    if (seen.has(at)) say(at, 'two entries for this mission');
    seen.add(at);
    const mission = chapter.missions.find((m) => m.blueprintKey === dialogue.blueprint);
    if (!mission) {
      say(at, `the chapter has no such mission (it has ${chapter.missions.map((m) => m.blueprintKey).join(', ')})`);
      continue;
    }
    for (const s of sources) {
      const scene = dialogue.scene[s as AuthoredSource];
      if (!scene) say(at, `missing the ${s} scene note`);
      else if (scene.length > AUTHORED_LIMITS.scene) say(at, `${s} scene note longer than ${AUTHORED_LIMITS.scene} characters`);
    }
    for (const s of ['en', 'fr', 'ru'] as const) if (dialogue.scene[s] && !sources.includes(s)) say(at, `this course is not taught from ${s}: remove the ${s} scene note`);

    // New lines: the character's, outside the blueprint's slots.
    const existing = new Map(mission.expressions.map((e) => [e.key, e]));
    const keys = new Set<string>();
    for (const line of dialogue.lines) {
      const where = `${at}/${line.key}`;
      if (existing.has(line.key)) say(where, 'the mission already has a line with this key');
      if (keys.has(line.key)) say(where, 'duplicate key');
      keys.add(line.key);
      if (line.by !== 'character') say(where, 'new lines are said by the character (the learner says the lines the mission already has)');
      if (line.slot !== '+') say(where, 'new lines take "slot": "+" (a line of the conversation the blueprint has no slot for)');
      if (!isIntentKey(line.intent)) say(where, `unknown intent "${line.intent}"`);
      for (const problem of linePhrasingProblems(line, track, sources)) say(where, problem);
    }

    // Rewrites: existing lines, as they will read; a blank only where the learner says their own name.
    for (const [key, rewrite] of Object.entries(dialogue.rewrite)) {
      const where = `${at}/${key} (rewrite)`;
      const line = existing.get(key);
      if (!line) {
        say(where, 'the mission has no line with this key');
        continue;
      }
      const meaningOf = (s: AuthoredSource) => {
        const own = line.meanings[s];
        return rewrite[s] ?? (own ? { m: own.meaning, n: own.contextNote ?? null, l: own.literalGloss ?? null } : undefined);
      };
      const merged = {
        text: rewrite.text ?? line.targetText ?? '',
        forms: { ...Object.fromEntries(line.forms.filter((f) => f.transliterationScheme !== null).map((f) => [f.transliterationScheme!, f.text])), ...rewrite.forms },
        en: meaningOf('en'),
        fr: meaningOf('fr'),
        ru: meaningOf('ru'),
        pron: rewrite.pron === undefined ? line.pronunciationNote : rewrite.pron,
      };
      const nameLine = line.speaker === 'learner' && line.intentKey === 'introduce_name';
      for (const problem of linePhrasingProblems(merged, track, sources, { allowBlank: nameLine })) say(where, problem);
      if (nameLine && /…/u.test(merged.text)) {
        for (const s of sources) if (!/…/u.test(meaningOf(s as AuthoredSource)?.m ?? '')) say(where, `the name is left blank in the text: leave it blank with "…" in the ${s} meaning too`);
      }
      // The app puts the name in place of each "…": one blank, one "…" (not "……", not "...").
      const texts = [merged.text, ...Object.values(merged.forms), ...sources.map((s) => meaningOf(s as AuthoredSource)?.m ?? '')];
      if (texts.some((t) => /……|\.\.\./u.test(t) || (t.match(/…/gu)?.length ?? 0) > 1)) say(where, 'leave the name blank with one "…" (U+2026), not "……" or "..."');
      for (const scheme of Object.keys(rewrite.forms)) if (!line.forms.some((f) => f.transliterationScheme === scheme)) say(where, `the line has no ${scheme} form to rewrite`);
    }

    // The conversation.
    const order = dialogue.order;
    const lineOf = (key: string) => dialogue.lines.find((l) => l.key === key) ?? existing.get(key);
    const speakerOf = (key: string): string | undefined => {
      const line = lineOf(key);
      return line ? ('by' in line ? line.by : line.speaker) : undefined;
    };
    if (order.length > CHAPTER_ONE_MAX_TURNS) say(at, `the conversation has ${order.length} turns: keep it to ${CHAPTER_ONE_MAX_TURNS} at most`);
    if (new Set(order).size !== order.length) say(at, 'a line comes twice in the conversation');
    for (const key of order) if (!lineOf(key)) say(at, `"${key}" in the order is neither a line of the mission nor a new line`);
    for (const e of mission.expressions) if (e.slotId !== null && !order.includes(e.key)) say(at, `the conversation leaves out the slot line "${e.key}" (${e.intentKey})`);
    for (const line of dialogue.lines) if (!order.includes(line.key)) say(at, `the new line "${line.key}" is not in the conversation`);
    const learner = order.filter((k) => speakerOf(k) === 'learner').length;
    const character = order.filter((k) => speakerOf(k) === 'character').length;
    if (character < 2) say(at, `the character needs at least 2 turns (it has ${character})`);
    if (character > learner) say(at, "the character speaks more than the learner: the mission is the learner's to speak");
    const cued = order.filter((k, i) => i > 0 && speakerOf(k) === 'learner' && speakerOf(order[i - 1]!) === 'character').length;
    if (cued < 2) say(at, 'at least 2 learner lines should answer a line of the character (put the character’s line right before)');

    // No two lines of the mission alike.
    const texts = new Map<string, string>();
    for (const e of mission.expressions) texts.set(normalize(dialogue.rewrite[e.key]?.text ?? e.targetText ?? ''), e.key);
    for (const line of dialogue.lines) {
      const other = texts.get(normalize(line.text));
      if (other) say(`${at}/${line.key}`, `says the same as "${other}"`);
      texts.set(normalize(line.text), line.key);
    }
  }
  if (problems.length > 0) return [...new Set(problems)];
  let result: SeedChapter;
  try {
    result = withChapterOneDialogue(chapter, overlay);
  } catch (e) {
    return [`does not make a valid chapter: ${e instanceof Error ? e.message : String(e)}`];
  }
  // A slot is filled by intent (closest register, then lowest difficulty): every slot must keep the line it had.
  for (const source of chapter.sourceLanguages) {
    const ctx = buildLanguageContext({ uiLocale: source === 'fr' ? 'fr-FR' : 'en-US', enrollmentId: '00000000-0000-4000-8000-000000000001', sourceLanguageCode: source, courseTrackId: chapter.courseTrackId });
    for (const [index, after] of result.missions.entries()) {
      const before = chapter.missions[index]!;
      const bp = findBlueprint(after.blueprintKey);
      if (!bp || !overlay.missions.some((m) => m.blueprint === after.blueprintKey)) continue;
      const bound = (mission: typeof after) =>
        new Map(realise(bp, ctx, seedExpressionsToCandidates(result, mission)).steps.flatMap((step) => step.expressions.map((e) => [e.slotId, e.id.slice(e.id.lastIndexOf(':') + 1)] as const)));
      const was = bound(before);
      for (const [slot, key] of bound(after)) {
        if (was.get(slot) !== key) say(after.blueprintKey, `slot "${slot}" would be filled by "${key}" instead of "${was.get(slot) ?? 'nothing'}": give "${key}" an intent no slot of the mission has`);
      }
    }
  }
  return [...new Set(problems)];
}
