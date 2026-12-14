import { OpenRouterClient } from '@langquest/ai/openrouter/client';
import { ttsCacheKey } from '@langquest/ai/speech/tts';
import { pcm16ToWav, sha256Hex } from '@langquest/ai/util';
import type {
  StudioAudioJob,
  StudioAudioAction,
  StudioAudioSelection,
  VarietyId,
} from '@langquest/contracts';
import { problem } from '../http/envelope';
import type { RequestServices } from './context';
import {
  allowance,
  audioBucket,
  audioSettings,
  checkAllowance,
  clipPrice,
  contentBucket,
  contentKey,
  courseKey,
  dollars,
  estimateAudio,
  learnerVoice,
  library,
  readPublished,
  type Manifest,
  type PublishedIndex,
} from './studio-audio-plan';
import type { Clip, Plan, Run } from './studio-audio-types';

const CURRENT = 'studio/current.json';
const PAGE = 800;
const onlyNew = () => new Headers({ 'If-None-Match': '*' });
const condition = (etag?: string) => (etag ? new Headers({ 'If-Match': etag }) : onlyNew());
const jobKey = (id: string, name: string) => 'studio/jobs/' + id + '/' + name;
const file = (job: StudioAudioJob, i: number) => 'audio/studio/' + job.id + '/' + i + '.wav';
const publicUrl = (s: RequestServices, key: string) =>
  s.service.storage.from(contentBucket).getPublicUrl(key).data.publicUrl;
const inactive = (job: StudioAudioJob) => job.phase === 'published' || job.phase === 'discarded';
export async function currentRun(s: RequestServices) {
  const obj = await audioBucket(s).get(CURRENT);
  if (!obj) return { run: null, etag: undefined };
  return {
    run: JSON.parse(new TextDecoder().decode(await obj.arrayBuffer())) as Run,
    etag: obj.httpEtag,
  };
}
async function readPart<T>(s: RequestServices, key: string): Promise<T> {
  const obj = await audioBucket(s).get(key);
  if (!obj) throw problem.conflict('Saved audio plan is missing.');
  return JSON.parse(new TextDecoder().decode(await obj.arrayBuffer())) as T;
}
async function save(s: RequestServices, run: Run, etag?: string) {
  run.nonce = crypto.randomUUID();
  const result = await audioBucket(s).put(CURRENT, JSON.stringify(run), {
    onlyIf: condition(etag),
  });
  if (!result) throw problem.conflict('The run changed. Refresh its progress.');
}
function audit(s: RequestServices, job: StudioAudioJob, action: string) {
  s.audit({
    action: 'lesson_audio.' + action,
    entityTable: 'lesson_audio_runs',
    entityId: job.id,
    after: {
      courses: job.selection.courses,
      lessons: job.estimate.lessons,
      mode: job.selection.mode,
      model: job.estimate.model,
      estimateUsd: job.estimate.estimateUsd,
      clips: job.estimate.clips,
      done: job.done,
      failed: job.failed,
      spentUsd: job.spentUsd,
    },
  });
}
export async function startRun(
  s: RequestServices,
  selection: StudioAudioSelection,
  digest: string,
) {
  const { run, etag } = await currentRun(s);
  if (run && !inactive(run.job)) throw problem.conflict('Finish or discard the current run first.');
  if (!s.config.env.OPENROUTER_API_KEY)
    throw problem.unsupported('Missing speech provider configuration.');
  // Never accept prices, job text, voices, bucket paths or release data from a browser.
  const { estimate, plan } = await estimateAudio(s, selection);
  if (estimate.digest !== digest)
    throw problem.conflict('The catalog, recordings or model changed. Recalculate the estimate.');
  if (!estimate.clips) throw problem.validation('No audio needs to be generated.');
  checkAllowance(estimate, estimate.estimateUsd, estimate.clips);
  const id = crypto.randomUUID();
  const job: StudioAudioJob = {
    id,
    startedAt: new Date().toISOString(),
    revision: 0,
    selection,
    estimate,
    phase: 'generating',
    done: 0,
    spentUsd: 0,
    failed: 0,
    skipped: 0,
    latestError: null,
    samples: [],
  };
  const put = async (name: string, value: unknown) => {
    if (!(await audioBucket(s).put(jobKey(id, name), JSON.stringify(value), { onlyIf: onlyNew() })))
      throw problem.conflict('The audio plan has already been saved.');
  };
  await put('plan', plan);
  for (let start = 0; start < plan.clips.length; start += PAGE * 4) {
    const tasks = [];
    for (let i = start; i < Math.min(plan.clips.length, start + PAGE * 4); i += PAGE)
      tasks.push(put('page-' + i / PAGE, plan.clips.slice(i, i + PAGE)));
    await Promise.all(tasks);
  }
  await save(s, { job, exceptions: [], nonce: '' }, etag);
  audit(s, job, 'started');
  return job;
}

async function upload(
  s: RequestServices,
  path: string,
  bytes: Uint8Array,
  mime: string,
  replace = false,
) {
  const { error } = await s.service.storage
    .from(contentBucket)
    .upload(path, bytes, {
      contentType: mime,
      cacheControl: replace ? '0' : '31536000',
      upsert: replace,
    });
  if (error) {
    // Immutable manifest writes can already exist after a lost acknowledgement.
    if (
      !replace &&
      mime === 'application/json' &&
      /duplicate|already exists/i.test(error.message)
    ) {
      const current = await readPublished<Manifest>(s, path);
      if ((await sha256Hex(JSON.stringify(current))) === (await sha256Hex(bytes))) return;
    }
    throw problem.provider('The content bucket could not save this file.');
  }
}

export async function publish(s: RequestServices, run: Run) {
  const { job, exceptions } = run;
  if (job.phase !== 'review' || job.done <= exceptions.length)
    throw problem.precondition('Generate a playable clip before publishing.');
  const plan = await readPart<Plan>(s, jobKey(job.id, 'plan'));
  const index = await readPublished<PublishedIndex>(s, 'index.json');
  if (index.files == null) throw problem.precondition('Missing published file list.');
  if (index.audioRun === job.id) return;
  const excluded = new Set(exceptions);
  const changes = new Map<string, Manifest>();
  const changedCourses = new Set<string>();
  for (const [i, course, source, ref] of plan.links) {
    if (excluded.has(i) || i >= job.done) continue;
    if (!changedCourses.has(course)) {
      if (index.files[courseKey(course)] !== plan.chapters[course])
        throw problem.conflict('The course changed during generation. Publication stopped.');
      changedCourses.add(course);
    }
    const read = async (key: string) => {
      const loaded = changes.get(key);
      if (loaded) return loaded;
      const path = index.files[key];
      if ((path ?? '') !== plan.base[key])
        throw problem.conflict('The audio release changed during this run. Publication stopped.');
      const doc: Manifest = path
        ? await readPublished<Manifest>(s, path)
        : { schemaVersion: 1, synthetic: true, generatedBy: 'LangQuest Studio', clips: {} };
      changes.set(key, doc);
      return doc;
    };
    const voices = await read(contentKey(course));
    const path = 'assets/' + file(job, i);
    const clip = plan.clips[i]!;
    if (source) {
      const narration = await read(contentKey(course, source));
      if (!narration.clips) throw problem.precondition('Incomplete narration manifest.');
      narration.clips[ref] = path;
      narration.voice ??= library.cast[clip.voice]!.label;
      voices.narration = [...new Set([...(voices.narration ?? []), source])];
    } else {
      if (!voices.lines) throw problem.precondition('Incomplete voice manifest.');
      voices.lines[ref] = { file: path, voice: clip.voice };
      (voices.voices ??= {})[clip.voice] = {
        model: job.estimate.model,
        label: library.cast[clip.voice]!.label,
      };
    }
  }
  // Create new manifests first. A single index change makes the release visible.
  const files = { ...index.files };
  const studioAudioBases = { ...index.studioAudioBases };
  for (const [key, doc] of changes) {
    const data = new TextEncoder().encode(JSON.stringify(doc));
    const path = key.replace(/\.json$/, '.' + (await sha256Hex(data)).slice(0, 12) + '.json');
    if (files[key] !== path) await upload(s, path, data, 'application/json');
    if (files[key] !== path) studioAudioBases[key] ??= plan.original[key]!;
    files[key] = path;
  }
  const fresh = await readPublished<PublishedIndex>(s, 'index.json');
  if (JSON.stringify(fresh) !== JSON.stringify(index))
    throw problem.conflict(
      'A release was published while these clips were preparing. Review the latest release.',
    );
  await audioBucket(s).put(jobKey(job.id, 'prior-index'), JSON.stringify(index), {
    onlyIf: onlyNew(),
  });
  await upload(
    s,
    'index.json',
    new TextEncoder().encode(
      JSON.stringify({
        ...index,
        files,
        studioAudioBases,
        publishedAt: new Date().toISOString(),
        audioRun: job.id,
      }),
    ),
    'application/json',
    true,
  );
}

async function render(s: RequestServices, run: Run, clip: Clip, profileId: string | null) {
  const { job } = run;
  const voice = library.cast[clip.voice]!;
  const { model } = job.estimate;
  const env = s.config.env;
  const client = new OpenRouterClient({
    apiKey: env.OPENROUTER_API_KEY!,
    baseUrl: env.OPENROUTER_BASE_URL,
    appName: 'LangQuest Studio',
    maxRetries: 0,
    defaultTimeoutMs: 35_000,
  });
  const start = Date.now();
  let billed: number | null = null;
  let audioSeconds: number | null = null;
  let errorCode: string | null = null;
  const uid = crypto.randomUUID();
  try {
    const response = await client.audio.speech(
      {
        input: clip.text === 'Lene dit' && clip.source === 'fr' ? 'Léné dit' : clip.text,
        model,
        voice: voice.voice,
        responseFormat: 'pcm',
        instructions: voice.instructions,
      },
      { requestId: uid, maxRetries: 0, signal: s.signal, timeoutMs: 35_000 },
    );
    const rate = response.sampleRateHz ?? 24000;
    const seconds = response.bytes.length / (rate * 2);
    if (Number.isFinite(seconds) && seconds >= 0) {
      audioSeconds = seconds;
      billed = clipPrice(model, clip, seconds);
    }
    if (
      !/^(audio\/(pcm|l16|raw)|application\/octet-stream)$/i.test(response.mimeType) ||
      response.bytes.length % 2 !== 0 ||
      seconds < 0.15 ||
      seconds > 120 ||
      rate < 8000 ||
      rate > 96000 ||
      (response.channels ?? 1) !== 1 ||
      !response.bytes.some((byte) => byte !== 0)
    ) {
      errorCode = 'unusable_audio';
      throw new Error('No playable mono PCM');
    }
    await upload(s, file(job, job.done), pcm16ToWav(response.bytes, rate), 'audio/wav');
  } catch {
    errorCode ??= billed === null ? 'provider_error' : 'storage_error';
  }
  // Charge the global production ledger only. Do not attach a learner, an enrollment or a device.
  const { error } = await s.service.from('ai_requests').insert({
    task: 'speech_synthesis',
    provider: 'openrouter',
    model,
    user_id: null,
    enrollment_id: null,
    profile_id: profileId,
    trace_id: uid,
    success: !errorCode,
    error_code: errorCode,
    estimated_cost_usd: billed,
    audio_seconds: audioSeconds,
    latency_ms: Date.now() - start,
    fallback_index: 0,
    redacted_log: {
      purpose: 'development',
      run: job.id,
      position: job.done,
      characters: clip.text.length,
    },
  });
  if (error)
    throw problem.provider('Unable to confirm this clip’s spending record. Generation paused.');
  job.spentUsd = dollars(job.spentUsd + (billed ?? 0));
  if (errorCode) {
    run.exceptions.push(job.done);
    job.failed++;
    job.latestError = errorCode;
  } else {
    const sample = { text: clip.text, part: clip.part, url: publicUrl(s, file(job, job.done)) };
    job.samples = [...job.samples.slice(-3), sample];
  }
}

export async function advance(s: RequestServices, action: StudioAudioAction) {
  const { run, etag } = await currentRun(s);
  if (!run || run.job.id !== action.id || run.job.revision !== action.revision || inactive(run.job))
    throw problem.conflict('This run changed. Refresh its progress.');
  const { job } = run;
  const storage = audioBucket(s);
  const lock = jobKey(job.id, 'lock-' + job.revision);
  // Serialise paid actions across browser tabs. Leave an independent attempt
  // marker so a lost acknowledgement can never cause an automatic second charge.
  let held = await storage.put(lock, crypto.randomUUID(), { onlyIf: onlyNew() });
  if (!held) {
    const existing = await storage.get(lock);
    if (existing) {
      await existing.body.cancel();
      if (Date.now() - existing.uploaded.getTime() > 75000)
        held = await storage.put(lock, crypto.randomUUID(), {
          onlyIf: condition(existing.httpEtag),
        });
    }
  }
  if (!held) throw problem.conflict('This step is already being processed.');
  try {
    if ((await currentRun(s)).etag !== etag)
      throw problem.conflict('Refresh this run to continue.');
    if (action.action === 'discard') {
      job.phase = 'discarded';
    } else if (action.action === 'review') {
      if (job.phase !== 'generating' || job.done <= run.exceptions.length)
        throw problem.precondition('No clips to review.');
      job.phase = 'review';
    } else if (action.action === 'publish') {
      await publish(s, run);
      job.phase = 'published';
    } else {
      if (job.phase !== 'generating') throw problem.conflict('This run has finished generating.');
      const [page, settings, budget] = await Promise.all([
        readPart<Clip[]>(s, jobKey(job.id, 'page-' + Math.floor(job.done / PAGE))),
        audioSettings(s),
        allowance(s),
      ]);
      if (!s.config.env.OPENROUTER_API_KEY)
        throw problem.unsupported('The speech provider is unavailable.');
      if (settings.model !== job.estimate.model)
        throw problem.conflict(
          'The Content creation model changed. No further clips were submitted.',
        );
      const item = page[job.done % PAGE]!;
      let reused = false;
      if (job.selection.mode === 'missing' && storage.head) {
        for (const lang of item.source ? [item.source] : (item.languages ?? [])) {
          const v = learnerVoice(
            settings.learner,
            (item.source ?? item.variety) as VarietyId,
            lang,
          );
          if (!v) continue;
          const k = await ttsCacheKey({ text: item.text, voiceId: v.voiceId });
          if (await storage.head('clips/' + k.replace(':', '/'))) {
            reused = true;
            break;
          }
        }
      }
      job.latestError = null;
      if (reused) {
        run.exceptions.push(job.done);
        job.skipped++;
      } else {
        checkAllowance(budget, clipPrice(settings.model, item), 1);
        const marker = await storage.put(jobKey(job.id, 'submitted-' + job.done), s.requestId, {
          onlyIf: onlyNew(),
        });
        if (marker) await render(s, run, item, settings.profileId);
        else {
          run.exceptions.push(job.done);
          job.failed++;
          job.latestError = 'unconfirmed';
        }
      }
      job.done++;
      if (job.done === job.estimate.clips) job.phase = 'review';
    }
    job.revision++;
    await save(s, run, etag);
    if (job.phase !== 'generating') audit(s, job, job.phase);
    return job;
  } finally {
    await storage.delete(lock).catch(() => undefined);
  }
}
