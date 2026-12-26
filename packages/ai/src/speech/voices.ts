/**
 * Public voice IDs and locale boundaries stay stable across providers.
 * Every selectable voice, including those referenced by older characters,
 * now uses Gemini PCM. A successful synthesis does not establish accent fidelity.
 */
import type { AudioEncoding, VarietyId } from '@langquest/contracts';
import type { SupportStatus } from '../capability/matrix';

export type VoiceGender = 'female' | 'male' | 'neutral';

export interface VoiceEntry {
  /** Stable LangQuest voice id (what the API/mobile reference). */
  voiceId: string;
  varietyId: VarietyId;
  model: string;
  /** Provider voice name exactly as OpenRouter expects it. */
  providerVoice: string;
  /**
   * Locale the voice is served as. INVARIANT: `resolveVariety(locale) === varietyId` — a voice may never declare
   * a locale that the capability registry maps to another variety (no MSA/Egyptian locale under a Levantine or
   * Darija voice). For dialect-instructed multilingual voices this is the track/regional locale, not the
   * vendor's catalogue language; `evidence` states how far the accent is established.
   */
  locale: string;
  gender: VoiceGender;
  /** Response format to request from OpenRouter (Gemini TTS only supports `pcm`). */
  responseFormat: 'pcm' | 'mp3';
  encoding: AudioEncoding;
  sampleRateHz: number;
  /** Always true for TTS (§8.6: reflect when a speaker is synthetic). */
  synthetic: true;
  status: SupportStatus;
  /** Optional regional option id this voice matches (e.g. `TW`, `CA`, `south`). */
  regionalOptionId: string | null;
  /** Delivery instruction passed to models that honour it (Gemini); keeps dialect intent explicit. */
  instructions: string | null;
  evidence: string;
}

export const COURSE_VOICE_MODEL = 'google/gemini-3.8-flash-tts';

/**
 * The model that speaks a line a learner is waiting on: a call's reply that no script holds, made for that learner and
 * never stored. The same named voices on Google's lighter model: on 2026-12-26 its clip of one line was whole after
 * 0.96 to 1.22 s in four tries, against 2.58 to 2.80 s for `COURSE_VOICE_MODEL`, and cost about a fifth less
 * (docs/provider-matrix/reply-speed-2026-12-25.md). Whatever is stored and heard again keeps `COURSE_VOICE_MODEL`:
 * the course's recordings and every shared clip were made with it.
 */
export const LIVE_VOICE_MODEL = 'google/gemini-3.8-flash-lite-tts';

/**
 * The provider voices of this registry that OpenRouter's catalog lists for `LIVE_VOICE_MODEL` (read 2026-12-25; it
 * lists the same thirty names for both models). On the live API with the lighter model, a test heard `Orus` on
 * 2026-12-26 and `Kore` on 2026-10-14 and 2026-11-11, when part of this registry used that model (until 2026-12-16,
 * with `Charon` and `Aoede` too, which no test recorded). `Puck` and `Sulafat` are listed, never asked. The regional
 * names the catalog lists for neither model (`en-gb-tutor-1`, `en-gb-tutor-14`, `fr-ca-tutor-1`) are left out: add
 * one only after it answered on the lighter model.
 */
const LIVE_PROVIDER_VOICES: ReadonlySet<string> = new Set(['Aoede', 'Charon', 'Kore', 'Orus', 'Puck', 'Sulafat']);

// Regional prompts tested with these voices. Keep spoken questions verbatim.
const delivery: Readonly<Partial<Record<string, string>>> = {
  'fr-ca-f-1': 'Lis le texte mot pour mot avec un accent montréalais naturel. Ne reformule rien et ne rajoute aucune syllabe.',
  'vi-m-1': 'Đọc bằng giọng Hà Nội chuẩn miền Bắc Việt Nam, ấm áp, tự nhiên. Read the text once.',
};

const gemini = (
  varietyId: VarietyId, voiceId: string, providerVoice: string, locale: string, gender: VoiceGender,
  status: SupportStatus, variety: string, regionalOptionId: string | null = null,
): VoiceEntry => ({
  voiceId, varietyId, model: COURSE_VOICE_MODEL, providerVoice, locale, gender, responseFormat: 'pcm',
  encoding: 'pcm16', sampleRateHz: 24_000, synthetic: true, status, regionalOptionId,
  instructions: delivery[voiceId] ?? `Speak in natural ${variety}. Read the exact text once in a warm conversational voice.`,
  evidence: status === 'limited'
    ? 'Gemini Flash TTS generated samples in this variety. Regional pronunciation needs native review.'
    : '2026-12-16 Gemini 3.8 Flash TTS playback check, 24 kHz PCM. No native review implied.',
});

export const VOICE_REGISTRY: Readonly<Record<VarietyId, readonly VoiceEntry[] | 'unsupported'>> = {
  'ar-levant': [
    gemini('ar-levant', 'ar-levant-f-1', 'Kore', 'ar-SY', 'female', 'limited', 'Levantine Arabic from Damascus', 'SY'),
    gemini('ar-levant', 'ar-levant-m-1', 'Charon', 'ar-SY', 'male', 'limited', 'Levantine Arabic from Damascus', 'SY'),
  ],
  ary: [
    gemini('ary', 'ary-f-1', 'Kore', 'ar-MA', 'female', 'limited', 'Moroccan Darija from Casablanca'),
    gemini('ary', 'ary-m-1', 'Charon', 'ar-MA', 'male', 'limited', 'Moroccan Darija from Casablanca'),
  ],
  arz: [
    gemini('arz', 'arz-f-1', 'Kore', 'ar-EG', 'female', 'verified', 'Cairene Egyptian Arabic'),
    gemini('arz', 'arz-m-1', 'Charon', 'ar-EG', 'male', 'verified', 'Cairene Egyptian Arabic'),
  ],
  arb: [
    gemini('arb', 'arb-m-1', 'Charon', 'ar', 'male', 'verified', 'Modern Standard Arabic (Fusha)'),
    gemini('arb', 'arb-f-1', 'Kore', 'ar', 'female', 'verified', 'Modern Standard Arabic (Fusha)'),
  ],
  yue: [
    gemini('yue', 'yue-f-1', 'Kore', 'zh-HK', 'female', 'limited', 'Hong Kong Cantonese (廣東話)'),
  ],
  cmn: [
    gemini('cmn', 'cmn-f-1', 'Aoede', 'zh-CN', 'female', 'verified', 'Beijing Mandarin', 'CN'),
    gemini('cmn', 'cmn-m-1', 'Orus', 'zh-CN', 'male', 'verified', 'Beijing Mandarin', 'CN'),
    gemini('cmn', 'cmn-f-2', 'Kore', 'zh-CN', 'female', 'verified', 'Beijing Mandarin'),
    gemini('cmn', 'cmn-tw-f-1', 'Kore', 'zh-TW', 'female', 'limited', 'Taiwanese Mandarin', 'TW'),
  ],
  en: [
    gemini('en', 'en-us-f-2', 'Kore', 'en-US', 'female', 'verified', 'General American English', 'US'),
    gemini('en', 'en-us-f-1', 'Aoede', 'en-US', 'female', 'verified', 'General American English', 'US'),
    gemini('en', 'en-us-m-1', 'Puck', 'en-US', 'male', 'verified', 'General American English', 'US'),
    gemini('en', 'en-gb-f-1', 'en-gb-tutor-1', 'en-GB', 'female', 'verified', 'British English from southern England', 'GB'),
    gemini('en', 'en-gb-m-1', 'en-gb-tutor-14', 'en-GB', 'male', 'verified', 'British English from southern England', 'GB'),
  ],
  da: [
    gemini('da', 'da-f-1', 'Aoede', 'da-DK', 'female', 'verified', 'Danish from Copenhagen'),
    gemini('da', 'da-m-1', 'Charon', 'da-DK', 'male', 'verified', 'Danish from Copenhagen'),
  ],
  fr: [
    gemini('fr', 'fr-fr-f-2', 'Kore', 'fr-FR', 'female', 'verified', 'French from France', 'FR'),
    gemini('fr', 'fr-fr-f-1', 'Aoede', 'fr-FR', 'female', 'verified', 'French from France', 'FR'),
    gemini('fr', 'fr-fr-m-1', 'Puck', 'fr-FR', 'male', 'verified', 'French from France', 'FR'),
    gemini('fr', 'fr-fr-f-3', 'Sulafat', 'fr-FR', 'female', 'verified', 'French from France'),
    gemini('fr', 'fr-ca-f-1', 'fr-ca-tutor-1', 'fr-CA', 'female', 'limited', 'Québec French', 'CA'),
  ],
  de: [
    gemini('de', 'de-f-1', 'Aoede', 'de-DE', 'female', 'verified', 'standard German from Germany'),
    gemini('de', 'de-m-1', 'Charon', 'de-DE', 'male', 'verified', 'standard German from Germany'),
  ],
  el: [
    gemini('el', 'el-f-1', 'Aoede', 'el', 'female', 'verified', 'Modern Greek from Athens'),
    gemini('el', 'el-m-1', 'Charon', 'el', 'male', 'verified', 'Modern Greek from Athens'),
  ],
  ht: [
    gemini('ht', 'ht-f-1', 'Sulafat', 'ht-HT', 'female', 'limited', 'Haitian Creole (Kreyòl ayisyen) from Port-au-Prince'),
  ],
  he: [
    gemini('he', 'he-f-1', 'Aoede', 'he', 'female', 'limited', 'modern Israeli Hebrew'),
  ],
  hi: [
    gemini('hi', 'hi-f-1', 'Aoede', 'hi-IN', 'female', 'verified', 'standard Hindi from Delhi'),
    gemini('hi', 'hi-m-1', 'Charon', 'hi-IN', 'male', 'verified', 'standard Hindi from Delhi'),
  ],
  it: [
    gemini('it', 'it-f-1', 'Aoede', 'it-IT', 'female', 'verified', 'standard Italian from Italy'),
    gemini('it', 'it-m-1', 'Charon', 'it-IT', 'male', 'verified', 'standard Italian from Italy'),
  ],
  ja: [
    gemini('ja', 'ja-f-1', 'Kore', 'ja-JP', 'female', 'verified', 'Japanese from Tokyo'),
    gemini('ja', 'ja-m-1', 'Charon', 'ja-JP', 'male', 'verified', 'Japanese from Tokyo'),
  ],
  ko: [
    gemini('ko', 'ko-f-1', 'Aoede', 'ko-KR', 'female', 'verified', 'Korean from Seoul'),
    gemini('ko', 'ko-m-1', 'Charon', 'ko-KR', 'male', 'verified', 'Korean from Seoul'),
  ],
  'pt-BR': [
    gemini('pt-BR', 'pt-br-f-1', 'Aoede', 'pt-BR', 'female', 'verified', 'Brazilian Portuguese from São Paulo'),
    gemini('pt-BR', 'pt-br-m-1', 'Charon', 'pt-BR', 'male', 'verified', 'Brazilian Portuguese from São Paulo'),
  ],
  'pt-PT': [
    gemini('pt-PT', 'pt-pt-m-1', 'Charon', 'pt-PT', 'male', 'verified', 'European Portuguese from Lisbon'),
    gemini('pt-PT', 'pt-pt-f-1', 'Aoede', 'pt-PT', 'female', 'verified', 'European Portuguese from Lisbon'),
  ],
  ro: [
    gemini('ro', 'ro-f-1', 'Aoede', 'ro-RO', 'female', 'verified', 'standard Romanian from Bucharest'),
    gemini('ro', 'ro-m-1', 'Charon', 'ro-RO', 'male', 'verified', 'standard Romanian from Bucharest'),
  ],
  ru: [
    gemini('ru', 'ru-f-1', 'Aoede', 'ru-RU', 'female', 'verified', 'Russian from Moscow'),
    gemini('ru', 'ru-m-1', 'Orus', 'ru-RU', 'male', 'verified', 'Russian from Moscow'),
  ],
  'es-419': [
    gemini('es-419', 'es-mx-f-1', 'Aoede', 'es-MX', 'female', 'verified', 'Mexican Spanish', 'MX'),
    gemini('es-419', 'es-mx-m-1', 'Charon', 'es-MX', 'male', 'verified', 'Mexican Spanish', 'MX'),
    gemini('es-419', 'es-419-f-2', 'Kore', 'es-419', 'female', 'verified', 'neutral Latin American Spanish'),
  ],
  'es-ES': [
    gemini('es-ES', 'es-es-f-2', 'Aoede', 'es-ES', 'female', 'verified', 'Castilian Spanish from Madrid with distinción'),
    gemini('es-ES', 'es-es-f-1', 'Kore', 'es-ES', 'female', 'verified', 'Castilian Spanish from Madrid with distinción'),
    gemini('es-ES', 'es-es-m-1', 'Charon', 'es-ES', 'male', 'verified', 'Castilian Spanish from Madrid with distinción'),
  ],
  sw: [
    gemini('sw', 'sw-f-1', 'Kore', 'sw-KE', 'female', 'limited', 'Kenyan Kiswahili'),
  ],
  rw: [
    gemini('rw', 'rw-f-1', 'Aoede', 'rw-RW', 'female', 'limited', 'Kinyarwanda from Kigali'),
  ],
  sv: [
    gemini('sv', 'sv-f-1', 'Aoede', 'sv-SE', 'female', 'verified', 'standard Swedish from Stockholm'),
    gemini('sv', 'sv-m-1', 'Charon', 'sv-SE', 'male', 'verified', 'standard Swedish from Stockholm'),
  ],
  ln: [
    gemini('ln', 'ln-f-1', 'Kore', 'ln-CD', 'female', 'limited', 'Lingala from Kinshasa in the Democratic Republic of the Congo'),
  ],
  uk: [
    gemini('uk', 'uk-f-1', 'Kore', 'uk-UA', 'female', 'verified', 'standard Ukrainian from Kyiv'),
    gemini('uk', 'uk-m-1', 'Charon', 'uk', 'male', 'verified', 'standard Ukrainian from Kyiv'),
  ],
  vi: [
    gemini('vi', 'vi-f-1', 'Aoede', 'vi-VN', 'female', 'verified', 'northern Vietnamese from Hanoi'),
    gemini('vi', 'vi-m-1', 'Orus', 'vi-VN', 'male', 'verified', 'northern Vietnamese from Hanoi'),
  ],
};

export const voicesForVariety = (variety: VarietyId): readonly VoiceEntry[] => {
  const entry = VOICE_REGISTRY[variety];
  return entry === 'unsupported' ? [] : entry;
};

const byVoiceId = new Map<string, VoiceEntry>();
for (const entry of Object.values(VOICE_REGISTRY)) {
  if (entry === 'unsupported') continue;
  for (const v of entry) byVoiceId.set(v.voiceId, v);
}
export const findVoice = (voiceId: string): VoiceEntry | null => byVoiceId.get(voiceId) ?? null;

/** The model that speaks a live line in this voice (`LIVE_VOICE_MODEL`), or null when the voice only has its own model. */
export const liveModelFor = (voice: VoiceEntry): string | null =>
  voice.model === COURSE_VOICE_MODEL && LIVE_PROVIDER_VOICES.has(voice.providerVoice) ? LIVE_VOICE_MODEL : null;

/** Default voice for a variety, honouring a regional option when a voice is tagged for it. */
export function defaultVoiceFor(variety: VarietyId, regionalOptionId?: string | null): VoiceEntry | null {
  const voices = voicesForVariety(variety);
  if (!voices.length) return null;
  const rank = (v: VoiceEntry) => (v.status === 'verified' ? 3 : v.status === 'vendor_documented' ? 2 : v.status === 'limited' ? 1 : 0);
  const regional = regionalOptionId ? voices.filter((v) => v.regionalOptionId === regionalOptionId) : [];
  const pool = regional.length ? regional : voices;
  return [...pool].sort((a, b) => rank(b) - rank(a))[0] ?? null;
}
