import { developmentRows, rowToModelProfile } from '@langquest/db/development-models';
import { readBudgetTotals, readSpendPolicy } from '@langquest/db/spending';
import { PricingTable } from '@langquest/ai/openrouter/pricing';
import { ModelProfileRegistry } from '@langquest/ai/profiles';
import { findVoice, defaultVoiceFor } from '@langquest/ai/speech/voices';
import { ttsCacheKey } from '@langquest/ai/speech/tts';
import { base64ToBytes, sha256Hex } from '@langquest/ai/util';
import {
  CREATION_TTS_DEFAULT,
  isCreationVoiceModel,
  type StudioAudioEstimate,
  type StudioCatalogFile,
  type StudioAudioSelection,
  type StudioTrackBlock,
  type VarietyId,
  type Narrator,
} from '@langquest/contracts';
import type { RequestServices } from './context';
import type { Plan, Clip, Link } from './studio-audio-types';
import { problem } from '../http/envelope';
import catalog from './studio-audio-catalog.json';

export const library: StudioCatalogFile = catalog as StudioCatalogFile;
export const contentBucket = 'langquest-content';
export const contentKey = (course: string, lang?: string) =>
  lang
    ? 'content/narration/' + lang + '/' + course + '.json'
    : 'content/voices/' + course + '.json';
export const courseKey = (course: string) => 'content/chapters/' + course + '.json';
export type PublishedIndex = {
  schemaVersion: number;
  files: Record<string, string>;
  publishedAt?: string;
  audioRun?: string;
  studioAudioBases?: Record<string, string>;
};
export type Manifest = {
  schemaVersion: number;
  clips?: Record<string, string>;
  narration?: string[];
  voices?: Record<string, { model: string; label: string }>;
  lines?: Record<string, { file: string; voice: string }>;
  synthetic?: boolean;
  generatedBy?: string;
  courseTrackId?: string;
  voice?: string;
};
export async function readPublished<T extends { schemaVersion: number }>(
  s: RequestServices,
  path: string,
): Promise<T> {
  if (!/^(?:index\.json|content\/[\w./-]+\.json)$/.test(path) || path.includes('..'))
    throw problem.precondition('Unexpected published file');
  const { data, error } = await s.service.storage.from(contentBucket).download(path);
  if (error || !data) throw problem.provider('Could not verify the published lesson catalog.');
  const json = JSON.parse(await data.text()) as T;
  if (json.schemaVersion !== 1) throw problem.precondition('Unknown course release format.');
  return json;
}
export async function unpack(id: string): Promise<StudioTrackBlock> {
  const compressed = base64ToBytes(library.blocks[id]!);
  const raw = new Blob([compressed as BlobPart])
    .stream()
    .pipeThrough(new DecompressionStream('gzip'));
  return (await new Response(raw).json()) as StudioTrackBlock;
}
export function audioBucket(s: RequestServices) {
  const b = s.config.bindings.COURSE_AUDIO;
  if (!b) throw problem.unsupported('Lesson audio storage is not configured.');
  return b;
}
export async function audioSettings(s: RequestServices) {
  const { data, error } = await s.service
    .from('ai_model_profiles')
    .select('*')
    .eq('task', 'speech_synthesis');
  if (error || !data) throw problem.provider('Unable to verify the Content creation model.');
  const override = developmentRows(data)
    .map(rowToModelProfile)
    .find((p) => p?.enabled && !p.targetVariety && !p.sourceLanguage);
  const model = override?.primaryModel ?? CREATION_TTS_DEFAULT;
  if (!isCreationVoiceModel(model) || !prices.get(model))
    throw problem.precondition('Choose a priced Gemini speech model under Content creation.');
  const learner = new ModelProfileRegistry();
  for (const row of data) {
    const p = rowToModelProfile(row);
    if (p?.enabled) learner.upsert(p, 'db');
  }
  return { model, learner, profileId: override?.id ?? null };
}
const prices = new PricingTable();
export const dollars = (amount: number) => Math.round(amount * 1e9) / 1e9;
export function clipPrice(model: string, clip: Clip, seconds?: number) {
  // Gemini speech output is approximately 25 audio tokens/s. Allow for
  // punctuation, pauses, the voice direction and slower non-Latin scripts.
  const text = clip.text;
  const length = [...text].length;
  const cps = /[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]/u.test(text) ? 4 : 13;
  const duration = seconds ?? Math.max(1.5, length / cps + 0.45);
  const input = length + (library.cast[clip.voice]?.instructions.length ?? 0);
  return prices.estimateSpeech(model, input, Math.ceil(duration * 25))!;
}
export async function allowance(s: RequestServices) {
  const policy = (await readSpendPolicy(s.service))?.policy.global;
  if (policy?.capUsd == null && policy?.maxRequests == null)
    return { remainingUsd: null, remainingCalls: null };
  const totals = await readBudgetTotals(s.service, new Date(), {
    global: true,
    userId: null,
    device: null,
  });
  return {
    remainingUsd:
      policy.capUsd == null ? null : Math.max(0, dollars(policy.capUsd - totals.global_usd)),
    remainingCalls:
      policy.maxRequests == null ? null : Math.max(0, policy.maxRequests - totals.global_requests),
  };
}
export function checkAllowance(
  budget: Awaited<ReturnType<typeof allowance>>,
  cost: number,
  calls: number,
) {
  if (
    (budget.remainingUsd !== null && budget.remainingUsd < cost) ||
    (budget.remainingCalls !== null && budget.remainingCalls < calls)
  )
    throw problem.precondition('This would exceed a global spending or request limit.');
}

async function inventory(s: RequestServices) {
  const bucket = audioBucket(s);
  if (!bucket.list) throw problem.unsupported('Unable to list saved course audio.');
  let cursor: string | undefined;
  const clips = new Set<string>();
  do {
    const page = await bucket.list({ prefix: 'clips/', limit: 1000, cursor });
    for (const o of page.objects) if (o.size > 0) clips.add(o.key);
    cursor = page.truncated ? page.cursor : undefined;
  } while (cursor);
  return clips;
}
export function learnerVoice(registry: ModelProfileRegistry, variety: VarietyId, source: Narrator) {
  const setting = registry.find({
    task: 'speech_synthesis',
    targetVariety: variety,
    sourceLanguage: source,
  });
  const v = setting?.params.voiceId ? findVoice(setting.params.voiceId) : null;
  return v?.varietyId === variety ? v : defaultVoiceFor(variety);
}
export async function estimateAudio(s: RequestServices, selection: StudioAudioSelection) {
  const { parts, mode, sources } = selection;
  const selected = new Set(selection.lessons);
  const targets = library.tracks.filter((t) => selection.courses.includes(t.id));
  if (
    targets.length !== selection.courses.length ||
    new Set(sources).size !== sources.length ||
    new Set(parts).size !== parts.length
  )
    throw problem.validation('Choose valid courses, languages and audio types.');
  if (parts.some((p) => p !== 'dialogue') && !sources.length)
    throw problem.validation('Choose an instruction language.');
  if (
    selection.lessons.length !== selected.size ||
    [...selected].some((id) => !targets.some((t) => t.lessons.some((l) => l.id === id)))
  )
    throw problem.validation('Choose lessons within the selected courses.');
  const [settings, index, stored, budget] = await Promise.all([
    audioSettings(s),
    readPublished<PublishedIndex>(s, 'index.json'),
    inventory(s),
    allowance(s),
  ]);
  const { model, learner } = settings;
  const plan: Plan = { clips: [], links: [], chapters: {}, base: {}, original: {} };
  type Candidate = {
    present: boolean;
    clip: Clip;
    links: Array<[string, Narrator | null, string]>;
    fallbacks: Set<string>;
  };
  const candidates = new Map<string, Candidate>();
  let total = 0,
    lessons = 0;
  for (const track of targets) {
    const id = track.id;
    const chosen = track.lessons
      .map((l, i) => ({ l, i }))
      .filter(({ l }) => !selected.size || selected.has(l.id));
    if (!chosen.length) continue;
    const languages = sources.filter((l) => track.sources.includes(l));
    if (!languages.length && !parts.includes('dialogue')) continue;
    const block = await unpack(id);
    const chapters = index.files[courseKey(id)];
    if (!chapters?.endsWith('.' + block.chapters + '.json'))
      throw problem.precondition(
        'Course content changed. Refresh the Studio lesson catalog for ' + track.names.en + '.',
      );
    plan.chapters[id] = chapters;
    lessons += chosen.length;
    const voicePath = index.files[contentKey(id)];
    if (!voicePath)
      throw problem.precondition('Missing published voice map for ' + track.names.en + '.');
    plan.base[contentKey(id)] = voicePath;
    plan.original[contentKey(id)] = contentKey(id).replace('.json', '.' + block.voices + '.json');
    const liveVoices =
      parts.includes('dialogue') && !voicePath.endsWith('.' + block.voices + '.json')
        ? await readPublished<Manifest>(s, voicePath)
        : null;
    function add(clip: Clip, ref: string, present: boolean) {
      const key = JSON.stringify([clip.voice, clip.text]);
      let c = candidates.get(key);
      if (!c) {
        c = { clip, present: false, links: [], fallbacks: new Set() };
        candidates.set(key, c);
      }
      total++;
      c.present ||= present;
      if (present && mode === 'missing') return;
      c.links.push([id, clip.source, ref]);
      if (stored.size) {
        for (const lang of clip.source ? [clip.source] : track.sources) {
          const voice = learnerVoice(learner, (clip.source ?? block.variety) as VarietyId, lang);
          if (voice) c.fallbacks.add(voice.voiceId);
        }
      }
    }
    if (parts.includes('dialogue')) {
      for (const { i } of chosen)
        for (const [ref, text, voice, exists] of block.lines[i]!.dialogue) {
          add(
            {
              voice,
              text,
              part: 'dialogue',
              source: null,
              variety: block.variety,
              languages: track.sources,
            },
            ref,
            liveVoices ? !!liveVoices.lines?.[ref]?.file : exists,
          );
        }
    }
    if (!parts.includes('narration') && !parts.includes('questions')) continue;
    for (const lang of languages) {
      const key = contentKey(id, lang);
      const path = index.files[key];
      plan.base[key] = path ?? '';
      plan.original[key] = block.narration[lang]
        ? key.replace('.json', '.' + block.narration[lang] + '.json')
        : plan.base[key]!;
      const all =
        !!path && !!block.narration[lang] && path.endsWith('.' + block.narration[lang] + '.json');
      const live = path && !all ? await readPublished<Manifest>(s, path) : null;
      const unique = new Set<string>();
      const register = (text: string, part: 'narration' | 'questions') => {
        if (!text.trim()) return;
        if (unique.has(text)) {
          total++;
          return;
        }
        unique.add(text);
        add(
          { voice: 'narrator-' + lang + '-sulafat', text, part, source: lang },
          text,
          all || !!live?.clips?.[text],
        );
      };
      for (const { i } of chosen) {
        const prompt = block.lines[i]!.prompts[lang]!;
        for (const part of ['questions', 'narration'] as const)
          if (parts.includes(part)) for (const t of prompt[part]) register(t, part);
      }
      if (chosen.length === track.lessons.length && parts.includes('narration'))
        for (const t of block.mix[lang] ?? []) register(t, 'narration');
    }
  }
  if (!lessons)
    throw problem.validation('No matching lessons for the chosen instruction language.');
  const rows = [...candidates.values()];
  // Only compute progressive keys when there are actually saved learner clips.
  if (stored.size) {
    for (let i = 0; i < rows.length; i += 100) {
      await Promise.all(
        rows.slice(i, i + 100).map(async (item) => {
          for (const voiceId of item.fallbacks) {
            const key =
              'clips/' + (await ttsCacheKey({ voiceId, text: item.clip.text })).replace(':', '/');
            if (stored.has(key)) {
              item.present = true;
              if (mode === 'missing') item.links = [];
              break;
            }
          }
        }),
      );
    }
  }
  let existing = 0,
    characters = 0,
    price = 0;
  const counts = { narration: 0, questions: 0, dialogue: 0 };
  for (const item of rows) {
    if (mode === 'regenerate' ? item.present : !item.links.length) existing++;
    if (!item.links.length) continue;
    if (selection.limit !== null && plan.clips.length >= selection.limit) continue;
    const i = plan.clips.push(item.clip) - 1;
    for (const ref of item.links) plan.links.push([i, ...ref] as Link);
    counts[item.clip.part]++;
    characters += [...item.clip.text].length;
    price += clipPrice(model, item.clip);
  }
  const estimateUsd = dollars(price);
  const digest = await sha256Hex(JSON.stringify([selection, model, estimateUsd, plan]));
  const estimate: StudioAudioEstimate = {
    model,
    lessons,
    digest,
    unique: rows.length,
    duplicates: total - rows.length,
    existing,
    characters,
    clips: plan.clips.length,
    counts,
    estimateUsd,
    ...budget,
    examples: plan.clips.slice(0, 3).map((c) => c.text),
  };
  return { plan, estimate };
}
