/** Regenerated from course content by export-flutter-content. Only public lesson
 * material lives here. Nothing learned from a learner is added to this index. */
import type { ConversationContext } from '@langquest/contracts';
import { ExplanationSchema, type Explanation } from '../prompts/builders';
import bank from './course-answers.json';
import { spokenKey } from './phrase';

const accepted: Readonly<Record<string, readonly string[]>> = bank.accept;
const help: Readonly<Record<string, readonly string[]>> = bank.help;

export function preparedAnswer(variety: string, reference: string, heard: string): boolean {
  const key = spokenKey(heard);
  if (!key) return false;
  const canonical = spokenKey(reference);
  return key === canonical || (accepted[variety + '|' + canonical]?.includes(key) ?? false);
}

function lookup(context: ConversationContext, line: string) {
  const { missionId, language } = context;
  if (!missionId) return undefined;
  return help[[missionId, language.targetVariety, language.sourceLanguage, line].join('|')];
}

export function scriptedLine(context: ConversationContext, line: string): boolean {
  return !!lookup(context, line);
}

/** An example request asks for something new. Other commands can use the
 * script only when its mission, exact last turn and language pair all match. */
export function preparedHelp(
  context: ConversationContext,
  line: string | null,
  command: 'hint' | 'translate' | 'meaning' | 'example',
): Explanation | null {
  if (!line || command === 'example') return null;
  const [meaning, note, target, gloss, reading] = lookup(context, line) ?? [];
  if (!meaning) return null;
  const hint = command === 'hint';
  if (hint && (!target || !gloss)) return null;
  const result = ExplanationSchema.safeParse({
    explanation: hint ? gloss : command === 'meaning' && note ? meaning + ' ' + note : meaning,
    example: hint ? { target, gloss, transliteration: reading ?? null } : null,
  });
  return result.success ? result.data : null;
}
