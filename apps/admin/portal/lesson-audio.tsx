import { useEffect, useRef, useState } from 'react';
import { AudioLines, Cpu, Pause, Play, RefreshCw, Upload } from 'lucide-react';
import type {
  StudioAudioAction,
  StudioAudioCatalog,
  StudioAudioJob,
  StudioAudioSelection,
} from '@langquest/contracts';
import { Button, Card, Notice, PageHeader, Spinner } from '@/src/components/ui';
import { useI18n } from '@/src/lib/i18n/client';
import { browserLongApi } from '@/src/lib/api-browser';
import { describeApiError } from '@/src/lib/api';
import { AudioSelection, usd, lessonsLabel } from './audio-selection';

const playable = (job: StudioAudioJob) => job.done - job.failed - job.skipped;
const waitForNext = () => new Promise((resolve) => setTimeout(resolve, 1100));

export function LessonAudio({ onModels }: { onModels: () => void }) {
  const { locale } = useI18n();
  const fr = locale === 'fr';
  const [data, setData] = useState<StudioAudioCatalog | null>(null);
  const [busy, setBusy] = useState<'refresh' | 'start' | StudioAudioAction['action'] | null>(
    'refresh',
  );
  const [error, setError] = useState('');
  const [stopping, setStopping] = useState(false);
  const running = useRef(false);
  const mounted = useRef(false);
  const job = data?.job;
  const active = job?.phase === 'review' || job?.phase === 'generating';
  const update = (next: StudioAudioJob | null) => {
    if (mounted.current) setData((old) => old && { ...old, job: next });
  };
  function refresh() {
    setBusy('refresh');
    setError('');
    void loadCatalog();
  }
  async function loadCatalog() {
    try {
      const state = await browserLongApi().call('adminCourseAudio');
      if (mounted.current) setData(state);
    } catch (e) {
      if (mounted.current) setError(describeApiError(e).message);
    } finally {
      if (mounted.current) setBusy(null);
    }
  }
  useEffect(() => {
    mounted.current = true;
    void loadCatalog();
    return () => {
      mounted.current = false;
      running.current = false;
    };
  }, []);
  async function step(current: StudioAudioJob, action: StudioAudioAction['action']) {
    const body: StudioAudioAction = { id: current.id, revision: current.revision, action };
    const result = await browserLongApi().call('adminCourseAudioAction', { body });
    update(result.job);
    return result.job;
  }
  async function generate(start?: { selection: StudioAudioSelection; digest: string }) {
    if (busy || running.current) return;
    running.current = true;
    setStopping(false);
    setError('');
    setBusy(start ? 'start' : 'generate');
    try {
      let current = job;
      if (start) {
        current = (
          await browserLongApi().call('adminCourseAudioStart', {
            body: { ...start, confirmed: true },
          })
        ).job;
        update(current);
        if (mounted.current) {
          window.scrollTo({ top: 0 });
          setBusy('generate');
        }
      }
      // A tab drives at most one paid call at a time. Never resume on mount,
      // refresh or transport failure. The Worker verifies every revision.
      while (running.current && current?.phase === 'generating') {
        await waitForNext();
        if (!running.current) break;
        current = await step(current, 'generate');
        if (current?.latestError) break;
      }
    } catch (e) {
      if (mounted.current) setError(describeApiError(e).message);
    } finally {
      running.current = false;
      if (mounted.current) {
        setBusy(null);
        setStopping(false);
      }
    }
  }
  async function finish(action: 'publish' | 'discard' | 'review') {
    if (!job || busy) return;
    const message =
      action === 'review'
        ? fr
          ? 'Terminer ce lot et vérifier les clips prêts ? Les clips restants ne seront pas générés.'
          : 'Finish this batch and review completed clips? Remaining clips will be left out.'
        : action === 'publish'
          ? fr
            ? 'Publier les enregistrements validés pour tous les apprenants ? Les clips existants correspondants seront remplacés.'
            : 'Publish the successful recordings for all learners? Matching published clips will be replaced.'
          : fr
            ? 'Abandonner ce lot sans le publier ? Les frais engagés restent dus.'
            : 'Discard this batch without publishing? Charges already incurred still apply.';
    if (!window.confirm(message)) return;
    setBusy(action);
    setError('');
    try {
      await step(job, action);
    } catch (e) {
      if (mounted.current) setError(describeApiError(e).message);
    } finally {
      if (mounted.current) setBusy(null);
    }
  }
  return (
    <>
      <PageHeader
        title={fr ? 'Audio des leçons' : 'Lesson audio'}
        description={
          fr
            ? 'Préparez les enregistrements des cours. Les clips manquants restent générés à la demande.'
            : 'Prepare recordings ahead of time. Missing clips still generate on demand during lessons.'
        }
        actions={
          <>
            <Button disabled={!!busy} icon={<Cpu size={15} />} onClick={onModels}>
              {fr ? 'Création de contenu' : 'Content creation'}
            </Button>
            <Button
              disabled={!!busy}
              loading={busy === 'refresh'}
              icon={<RefreshCw size={14} />}
              onClick={refresh}
            >
              {fr ? 'Actualiser' : 'Refresh'}
            </Button>
          </>
        }
      />
      <div className="space-y-4">
        {error && (
          <div role="alert">
            <Notice tone="error">
              {error} {fr ? 'Actualisez pour vérifier le lot.' : 'Refresh to check the batch.'}
            </Notice>
          </div>
        )}
        {data && !data.canGenerate && (
          <Notice>
            {fr
              ? 'Seuls les super administrateurs peuvent lancer un lot ou publier des clips.'
              : 'Only super admins can generate or publish clips. You can review estimates.'}
          </Notice>
        )}
        {data && active && job ? (
          <div className="audio-layout">
            <Card
              title={
                <>
                  <AudioLines size={16} />
                  {job.phase === 'review'
                    ? fr
                      ? 'Vérifier avant publication'
                      : 'Review before publishing'
                    : busy === 'generate'
                      ? fr
                        ? 'Génération en cours'
                        : 'Generating audio'
                      : fr
                        ? 'Lot en pause'
                        : 'Batch paused'}
                </>
              }
            >
              <div className="space-y-4">
                <p className="text-sm">
                  {data.courses
                    .filter((c) => job.selection.courses.includes(c.id))
                    .map((c) => c.names[fr ? 'fr' : 'en'])
                    .join(', ')}{' '}
                  · {lessonsLabel(job.estimate.lessons, fr)} ·{' '}
                  {job.selection.mode === 'missing'
                    ? fr
                      ? 'Manquants'
                      : 'Missing only'
                    : fr
                      ? 'Régénération'
                      : 'Regenerate'}
                </p>
                <div role="status">
                  <div className="mb-2 flex flex-wrap items-center justify-between gap-2">
                    <strong>
                      {job.done} / {job.estimate.clips} clips
                    </strong>
                    <span className="text-xs text-fg-muted">
                      {playable(job)} {fr ? 'prêts' : 'ready'} · {job.skipped}{' '}
                      {fr ? 'ignorés' : 'skipped'} · {job.failed} {fr ? 'échecs' : 'failed'}
                    </span>
                  </div>
                  <progress
                    className="h-2 w-full"
                    aria-label={fr ? 'Progression' : 'Generation progress'}
                    value={job.done}
                    max={job.estimate.clips}
                  />
                </div>
                {job.phase === 'generating' ? (
                  <Notice>
                    {fr
                      ? 'Gardez cet onglet ouvert. Si vous quittez cette page, la génération s’arrête après le clip en cours. Vous pourrez reprendre ici.'
                      : 'Keep this tab open. Leaving this page pauses generation after the current clip. Resume here anytime.'}
                  </Notice>
                ) : (
                  <Notice tone={playable(job) ? 'success' : 'warning'}>
                    {playable(job)
                      ? fr
                        ? 'Seuls les clips réussis seront publiés. Les autres enregistrements resteront inchangés.'
                        : 'Only successful clips will be published. Other recordings stay unchanged.'
                      : fr
                        ? 'Aucun clip prêt. Abandonnez le lot pour recommencer.'
                        : 'No clips are ready. Discard the batch to start again.'}
                  </Notice>
                )}
                {!!job.failed && (
                  <Notice tone="warning">
                    {fr
                      ? 'Certains clips ont échoué. Aucun nouvel essai automatique.'
                      : 'Some clips failed. They will not be retried automatically.'}{' '}
                    {job.latestError && <code>{job.latestError}</code>}
                  </Notice>
                )}
                {!!job.samples.length && (
                  <section className="space-y-2">
                    <h3 className="font-semibold">{fr ? 'Derniers extraits' : 'Latest samples'}</h3>
                    {job.samples.map((sample) => (
                      <div className="audio-sample" key={sample.url}>
                        <span>{sample.text}</span>
                        <audio aria-label={sample.text} controls preload="none" src={sample.url} />
                      </div>
                    ))}
                  </section>
                )}
              </div>
            </Card>
            <Card title={fr ? 'Coût du lot' : 'Batch cost'}>
              <div className="space-y-3 text-sm">
                <div className="break-all text-xs text-fg-muted">{job.estimate.model}</div>
                <strong className="block text-xl tabular-nums">{usd(job.spentUsd, fr)}</strong>
                <p className="text-fg-muted">
                  {fr
                    ? 'Estimation cumulée selon la durée audio. Prévision initiale de '
                    : 'Estimated so far from recorded duration. Original estimate '}
                  {usd(job.estimate.estimateUsd, fr)}.
                </p>
                {data.canGenerate && (
                  <div className="flex flex-wrap gap-2">
                    {job.phase === 'review' ? (
                      <Button
                        variant="primary"
                        icon={<Upload size={16} />}
                        disabled={!!busy || !playable(job)}
                        loading={busy === 'publish'}
                        onClick={() => finish('publish')}
                      >
                        {fr ? 'Publier' : 'Publish'} ({playable(job)})
                      </Button>
                    ) : busy === 'generate' ? (
                      <Button
                        icon={<Pause size={16} />}
                        loading={stopping}
                        onClick={() => {
                          running.current = false;
                          setStopping(true);
                        }}
                      >
                        {stopping ? (fr ? 'Arrêt en cours' : 'Pausing') : 'Pause'}
                      </Button>
                    ) : (
                      <Button
                        variant="primary"
                        icon={<Play size={15} />}
                        disabled={!!busy}
                        onClick={() => generate()}
                      >
                        {fr ? 'Reprendre' : 'Resume'}
                      </Button>
                    )}
                    {job.phase === 'generating' && busy !== 'generate' && playable(job) > 0 && (
                      <Button
                        disabled={!!busy}
                        loading={busy === 'review'}
                        onClick={() => finish('review')}
                      >
                        {fr ? 'Terminer et vérifier' : 'Finish and review'}
                      </Button>
                    )}
                    <Button
                      disabled={!!busy}
                      variant="danger"
                      loading={busy === 'discard'}
                      onClick={() => finish('discard')}
                    >
                      {fr ? 'Abandonner' : 'Discard'}
                    </Button>
                  </div>
                )}
                <p className="text-xs text-fg-muted">
                  {fr
                    ? 'Un seul lot partagé à la fois. Les enregistrements restent hors des leçons jusqu’à publication.'
                    : 'One shared batch at a time. Recordings stay out of lessons until you publish.'}
                </p>
              </div>
            </Card>
          </div>
        ) : data ? (
          <>
            {job && (
              <Notice tone={job.phase === 'published' ? 'success' : 'info'}>
                {job.phase === 'published'
                  ? fr
                    ? 'Dernier lot publié'
                    : 'Last batch published'
                  : fr
                    ? 'Dernier lot abandonné'
                    : 'Last batch discarded'}{' '}
                · {playable(job)} {playable(job) === 1 ? 'clip' : 'clips'} · {usd(job.spentUsd, fr)}{' '}
                {fr ? 'estimés' : 'estimated'}
              </Notice>
            )}
            <AudioSelection
              key={job?.id ?? 'new'}
              courses={data.courses}
              canGenerate={data.canGenerate}
              starting={!!busy}
              onStart={(selection, digest) => generate({ selection, digest })}
            />
          </>
        ) : (
          busy && <Spinner />
        )}
      </div>
    </>
  );
}
