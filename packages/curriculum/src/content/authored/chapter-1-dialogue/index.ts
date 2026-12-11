/**
 * Chapter 1's conversations, course by course (`../../chapter-one-dialogue.ts`): what each mission's character says
 * around the learner's lines, and the order of each scene. AI-assisted drafts: `review_needed`, never native-reviewed.
 * Each file passes `checkChapterOneDialogue` (`content/chapter-one-dialogue.test.ts`). A course without a file keeps
 * the chapter 1 it had.
 */
import type { CourseTrackId } from '@langquest/contracts';
import { chapterOneDialogueFor, type ChapterOneDialogueInput } from '../../chapter-one-dialogue';
import arabicEastern from './arabic-eastern.json';
import arabicEgyptian from './arabic-egyptian.json';
import arabicMoroccan from './arabic-moroccan.json';
import arabicMsa from './arabic-msa.json';
import chineseCantonese from './chinese-cantonese.json';
import chineseMandarin from './chinese-mandarin.json';
import danish from './danish.json';
import english from './english.json';
import french from './french.json';
import german from './german.json';
import greek from './greek.json';
import haitianCreole from './haitian-creole.json';
import hebrew from './hebrew.json';
import hindi from './hindi.json';
import italian from './italian.json';
import japanese from './japanese.json';
import kinyarwanda from './kinyarwanda.json';
import korean from './korean.json';
import lingala from './lingala.json';
import portugueseBrazilian from './portuguese-brazilian.json';
import portugueseEuropean from './portuguese-european.json';
import romanian from './romanian.json';
import russian from './russian.json';
import spanishLatinAmerican from './spanish-latin-american.json';
import spanishSpain from './spanish-spain.json';
import swahili from './swahili.json';
import swedish from './swedish.json';
import ukrainian from './ukrainian.json';
import vietnamese from './vietnamese.json';

/** Every overlay, as written (Chinese Simplified shares Mandarin's chapter 1, and its overlay). */
export const CHAPTER_ONE_DIALOGUE_INPUTS: readonly ChapterOneDialogueInput[] = [
  russian,
  spanishSpain,
  spanishLatinAmerican,
  italian,
  lingala,
  kinyarwanda,
  chineseMandarin,
  arabicMoroccan,
  chineseCantonese,
  korean,
  japanese,
  arabicEgyptian,
  arabicEastern,
  arabicMsa,
  portugueseBrazilian,
  portugueseEuropean,
  romanian,
  german,
  danish,
  swedish,
  hindi,
  vietnamese,
  greek,
  swahili,
  french,
  english,
  hebrew,
  ukrainian,
  haitianCreole,
] as ChapterOneDialogueInput[];

const SHARED: Partial<Record<CourseTrackId, CourseTrackId>> = { 'chinese-simplified': 'chinese-mandarin' };

/** The overlay of [track]'s chapter 1, when it has one (written and checked; see [liveChapterOneDialogueOf]). */
export function chapterOneDialogueOf(track: CourseTrackId): ChapterOneDialogueInput | undefined {
  const own = CHAPTER_ONE_DIALOGUE_INPUTS.find((d) => d.track === track);
  if (own) return own;
  const shared = SHARED[track];
  const source = shared ? CHAPTER_ONE_DIALOGUE_INPUTS.find((d) => d.track === shared) : undefined;
  return source ? chapterOneDialogueFor(track, source) : undefined;
}

/**
 * The courses whose conversations reach the apps. Chapter 1 is voiced throughout by recordings bundled with the app
 * (`synthesize-bundle-audio`, a paid run the owner approves), so a course's conversations go live in the same change
 * as their recordings; until then the course keeps the chapter 1 it had.
 */
export const LIVE_CONVERSATION_TRACKS: ReadonlySet<CourseTrackId> = new Set<CourseTrackId>([
  'arabic-eastern',
  'arabic-egyptian',
  'arabic-moroccan',
  'arabic-msa',
  'chinese-cantonese',
  'chinese-mandarin',
  'chinese-simplified',
  'danish',
  'english',
  'french',
  'german',
  'greek',
  'haitian-creole',
  'hebrew',
  'hindi',
  'italian',
  'japanese',
  'kinyarwanda',
  'korean',
  'lingala',
  'portuguese-brazilian',
  'portuguese-european',
  'romanian',
  'russian',
  'spanish-latin-american',
  'spanish-spain',
  'swahili',
  'swedish',
  'ukrainian',
  'vietnamese',
]);

/** The overlay the apps get for [track]'s chapter 1: its overlay once the course is in [LIVE_CONVERSATION_TRACKS]. */
export const liveChapterOneDialogueOf = (track: CourseTrackId): ChapterOneDialogueInput | undefined => (LIVE_CONVERSATION_TRACKS.has(track) ? chapterOneDialogueOf(track) : undefined);
