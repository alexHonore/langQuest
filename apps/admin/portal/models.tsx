import { useCallback, useEffect, useMemo, useState } from 'react';
import { ArrowLeft, Check, RotateCcw, GraduationCap, Clapperboard } from 'lucide-react';
import { isCreationVoiceModel, CREATION_TTS_DEFAULT } from '@langquest/contracts';
import type {
  AiTaskName,
  ModelPurpose,
  ModelProfile,
  ModelsListResponse,
  ModelConfigPutRequest,
} from '@langquest/contracts';
import { ApiClientError, describeApiError } from '@/src/lib/api';
import { browserApi, browserLongApi } from '@/src/lib/api-browser';
import { useI18n } from '@/src/lib/i18n/client';
import {
  Button,
  Card,
  Field,
  Input,
  Notice,
  PageHeader,
  Select,
  Textarea,
} from '@/src/components/ui';

const tasks: Record<AiTaskName, [string, string]> = {
  character_dialogue: ['Conversation', 'Conversation'],
  learner_evaluation: ['Learner feedback', 'Évaluation'],
  pronunciation_feedback: ['Pronunciation feedback', 'Retour sur la prononciation'],
  meaning_assessment: ['Answer validation', 'Validation des réponses'],
  speech_recognition: ['Speech recognition', 'Reconnaissance vocale'],
  speech_synthesis: ['Narration voices', 'Voix de narration'],
  source_explanation: ['Explanations', 'Explications'],
  content_generation: ['Exercise and lesson generation', 'Génération de leçons et d’exercices'],
  scene_planning: ['Scene planning', 'Planification de scènes'],
  language_quality_check: ['Language quality', 'Qualité linguistique'],
  realtime_conversation: ['Live call pipeline', 'Appels en direct'],
  pronunciation_assessment: ['Pronunciation scoring', 'Évaluation de la prononciation'],
  transcription_alignment: ['Transcript alignment', 'Alignement des transcriptions'],
};

const creationTasks: Partial<typeof tasks> = {
  speech_synthesis: ['Voice generation', 'Génération de voix'],
  speech_recognition: ['Transcription', 'Transcription'],
  source_explanation: ['Transcript translation', 'Traduction des transcriptions'],
  language_quality_check: ['Lesson quality checks', 'Contrôle des leçons'],
};

function taskName(task: AiTaskName, purpose: ModelPurpose, fr: boolean) {
  const name = purpose === 'development' ? (creationTasks[task] ?? tasks[task]) : tasks[task];
  return name[fr ? 1 : 0];
}

const groups = {
  learner: {
    icon: GraduationCap,
    title: ['Learner usage', 'Utilisation par les apprenants'],
    detail: [
      'Validate answers, respond in conversations and give feedback during practice.',
      'Valider les réponses, dialoguer et donner des conseils pendant les séances.',
    ],
  },
  development: {
    icon: Clapperboard,
    title: ['Content creation', 'Création de contenu'],
    detail: [
      'Generate voices, scenes and exercises for future lessons. Published content stays the same.',
      'Générer les voix, scènes et exercices des prochaines leçons. Le contenu publié reste inchangé.',
    ],
  },
} as const;

type GroupProps = { purpose: ModelPurpose; onSelect: (purpose: ModelPurpose) => void };
export function ModelGroups({
  purpose,
  onSelect,
}: Omit<GroupProps, 'purpose'> & { purpose?: ModelPurpose }) {
  const { locale } = useI18n();
  const i = locale === 'fr' ? 1 : 0;
  return (
    <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
      {(['learner', 'development'] as const).map((value) => {
        const group = groups[value];
        const Icon = group.icon;
        const active = value === purpose;
        return (
          <button
            type="button"
            key={value}
            aria-pressed={purpose ? active : undefined}
            onClick={() => onSelect(value)}
            className={
              'rounded-xl border p-4 text-left transition-colors hover:border-accent ' +
              (active ? 'border-accent bg-accent-soft' : 'border-border bg-panel')
            }
          >
            <span className="flex items-center gap-2 font-semibold text-accent-text">
              <Icon size={19} />
              {group.title[i]}
              {active && <Check className="ml-auto" size={16} />}
            </span>
            <span className="mt-2 block text-sm text-fg-muted">{group.detail[i]}</span>
          </button>
        );
      })}
    </div>
  );
}

type Scope = { task: AiTaskName; targetVariety: string | null; sourceLanguage: string | null };
const key = (p: Scope) => [p.task, p.targetVariety, p.sourceLanguage].join('/');
type Route = { active: ModelProfile; stored?: ModelProfile; initial?: ModelProfile };
function routesFor(data: ModelsListResponse) {
  const rows = new Map<string, Route>();
  for (const p of data.defaults) rows.set(key(p), { active: p, initial: p });
  for (const p of data.profiles) {
    const initial = rows.get(key(p))?.initial;
    if (p.enabled || initial)
      rows.set(key(p), {
        active: p.enabled ? p : initial!,
        stored: p,
        ...(initial ? { initial } : {}),
      });
  }
  return [...rows.values()].sort(
    (a, b) => Number(!!a.active.targetVariety) - Number(!!b.active.targetVariety),
  );
}

function failure(error: unknown) {
  if (
    error instanceof ApiClientError &&
    error.details &&
    typeof error.details === 'object' &&
    'smokeTests' in error.details &&
    Array.isArray(error.details.smokeTests)
  ) {
    return [
      error.message,
      ...error.details.smokeTests.filter((t) => !t.passed).map((t) => t.name + ' · ' + t.detail),
    ].join(' ');
  }
  return describeApiError(error).message;
}

function ModelEditor({
  purpose,
  route,
  data,
  close,
  done,
}: {
  purpose: ModelPurpose;
  route: Route;
  data: ModelsListResponse;
  close: () => void;
  done: () => Promise<void>;
}) {
  const { locale } = useI18n();
  const fr = locale === 'fr';
  const { active } = route;
  const synthesis = active.task === 'speech_synthesis' && purpose === 'learner';
  const cast = active.task === 'speech_synthesis' && purpose === 'development';
  const locales = [...new Set(data.voices.map((v) => v.varietyId))].sort();
  const [variety, setVariety] = useState(active.targetVariety ?? '');
  const [primary, setPrimary] = useState(active.primaryModel);
  const [chain, setChain] = useState(active.fallbackModels.join('\n'));
  const [voiceId, setVoiceId] = useState(active.params.voiceId ?? '');
  const [confirm, setConfirm] = useState<'apply' | 'restore' | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const scope = key({ ...active, targetVariety: variety || null });
  const saved = data.profiles.find((p) => key(p) === scope);
  const base = saved?.enabled ? saved : active;
  const voice = data.voices.find((v) => v.voiceId === voiceId && v.varietyId === variety);
  const proposed = synthesis ? (voice?.model ?? '') : primary.trim();
  const fallbacks =
    synthesis || cast
      ? []
      : chain
          .split(/[,\n]/)
          .map((id) => id.trim())
          .filter(Boolean);
  const sequence = [proposed, ...fallbacks];
  const valid =
    (!cast || isCreationVoiceModel(proposed)) &&
    sequence.every((v) => /^[^\s/]+\/[^\s]+$/.test(v)) &&
    new Set(sequence).size === sequence.length;
  const changed = synthesis
    ? !!voice && voiceId !== saved?.params.voiceId
    : proposed !== base.primaryModel ||
      JSON.stringify(fallbacks) !== JSON.stringify(base.fallbackModels);
  const title = taskName(active.task, purpose, fr);
  const group = groups[purpose].title[fr ? 1 : 0];
  const reset = fr ? 'Rétablir les valeurs par défaut' : 'Restore defaults';
  const scopeName = variety || (fr ? 'Toutes les langues' : 'All languages');
  async function submit() {
    if (!confirm || busy) return;
    setBusy(true);
    setError('');
    const restore = confirm === 'restore';
    const source = restore ? saved : base;
    if (!source) {
      setBusy(false);
      return;
    }
    const payload: ModelConfigPutRequest = {
      purpose,
      task: source.task,
      targetVariety: (variety || null) as ModelProfile['targetVariety'],
      sourceLanguage: source.sourceLanguage,
      provider: source.provider,
      primaryModel: restore ? source.primaryModel : proposed,
      fallbackModels: restore ? source.fallbackModels : fallbacks,
      params: !restore && synthesis ? { ...source.params, voiceId } : source.params,
      latencyClass: source.latencyClass,
      dailyBudgetUsd: source.dailyBudgetUsd,
      enabled: !restore,
      requireSmokeTests: !restore,
      expectedVersion: saved?.version ?? 0,
    };
    try {
      await browserLongApi().call('adminModelConfigPut', {
        params: { task: active.task },
        body: payload,
        idempotencyKey: crypto.randomUUID(),
      });
      await done();
    } catch (e) {
      setError(failure(e));
      setConfirm(null);
    } finally {
      setBusy(false);
    }
  }
  return (
    <div className="space-y-4">
      <Button onClick={close} disabled={busy} variant="ghost" icon={<ArrowLeft size={16} />}>
        {fr ? 'Modèles' : 'AI models'}
      </Button>
      <PageHeader
        title={title}
        description={
          group + ' · ' + scopeName + (active.sourceLanguage ? ' · ' + active.sourceLanguage : '')
        }
      />
      <Card title={fr ? 'Configuration du modèle' : 'Model configuration'}>
        <div className="max-w-2xl space-y-4">
          {error && <Notice tone="error">{error}</Notice>}
          <fieldset disabled={busy || !!confirm} className="space-y-4">
            {synthesis ? (
              <>
                <Field label={fr ? 'Langue cible' : 'Target language'}>
                  {(id) => (
                    <Select
                      id={id}
                      value={variety}
                      onChange={(e) => {
                        setVariety(e.target.value);
                        setVoiceId('');
                      }}
                    >
                      <option value="">{fr ? 'Choisir une langue' : 'Select a language'}</option>
                      {locales.map((l) => (
                        <option key={l} value={l}>
                          {l}
                        </option>
                      ))}
                    </Select>
                  )}
                </Field>
                <Field label={fr ? 'Voix et modèle' : 'Voice and model'}>
                  {(id) => (
                    <Select id={id} value={voiceId} onChange={(e) => setVoiceId(e.target.value)}>
                      <option value="">{fr ? 'Choisir une voix' : 'Select a voice'}</option>
                      {data.voices
                        .filter((v) => v.varietyId === variety)
                        .map((v) => (
                          <option key={v.voiceId} value={v.voiceId}>
                            {v.providerVoice} · {v.locale} · {v.model}
                          </option>
                        ))}
                    </Select>
                  )}
                </Field>
                <p className="text-fg-muted">
                  {fr
                    ? 'Seules les voix compatibles avec cette langue sont proposées.'
                    : 'Only voices registered for the selected language are shown.'}
                </p>
              </>
            ) : (
              <>
                <Field
                  label={fr ? 'Modèle principal' : 'Primary model'}
                  hint={
                    cast
                      ? fr
                        ? 'Un modèle Gemini TTS pour les dialogues et la narration. Les voix des personnages sont conservées.'
                        : 'Use a Gemini TTS model for lesson dialogue and narration. Characters keep their assigned voices.'
                      : fr
                        ? 'Choisissez un modèle ou saisissez son identifiant OpenRouter.'
                        : 'Choose a catalog entry or enter an OpenRouter model ID.'
                  }
                >
                  {(id) => (
                    <Input
                      id={id}
                      list="catalog"
                      value={primary}
                      autoComplete="off"
                      onChange={(e) => setPrimary(e.target.value)}
                    />
                  )}
                </Field>
                <datalist id="catalog">
                  {(cast
                    ? [
                        ...new Set([
                          CREATION_TTS_DEFAULT,
                          'google/gemini-3.8-flash-lite-tts',
                          ...data.availableModels.map((m) => m.id).filter(isCreationVoiceModel),
                        ]),
                      ]
                    : data.availableModels.map((m) => m.id)
                  ).map((id) => (
                    <option key={id} value={id} />
                  ))}
                </datalist>
                {!cast && (
                  <Field
                    label={fr ? 'Modèles de secours' : 'Fallback models'}
                    hint={
                      fr
                        ? 'Un modèle par ligne, par ordre de priorité.'
                        : 'One model ID per line, in priority order.'
                    }
                  >
                    {(id) => (
                      <Textarea
                        id={id}
                        rows={4}
                        value={chain}
                        onChange={(e) => setChain(e.target.value)}
                      />
                    )}
                  </Field>
                )}
                {!valid && (
                  <Notice tone="warning">
                    {cast
                      ? fr
                        ? 'Choisissez un modèle Gemini TTS compatible.'
                        : 'Choose a compatible Gemini TTS model.'
                      : fr
                        ? 'Chaque identifiant doit être distinct et au format fournisseur/modèle.'
                        : 'Use distinct provider/model IDs for the primary and each fallback.'}
                  </Notice>
                )}
              </>
            )}
          </fieldset>
          <div className="break-all text-sm text-fg-muted">
            {fr ? 'Modèle actuel' : 'Currently active'} ·{' '}
            {synthesis && !saved?.enabled
              ? fr
                ? 'Voix par défaut'
                : 'Default voice'
              : base.primaryModel}
          </div>
          {route.initial && !synthesis && (
            <div className="break-all text-sm text-fg-muted">
              {fr ? 'Par défaut' : 'Built-in default'} · {route.initial.primaryModel}
            </div>
          )}
          {confirm ? (
            <div className="space-y-3">
              <Notice tone="warning">
                <div className="mb-1 font-semibold">
                  {group} · {title} · {scopeName}
                </div>
                {confirm === 'restore' ? (
                  fr ? (
                    'Désactiver cette personnalisation et rétablir le choix par défaut ?'
                  ) : (
                    'Remove this override and return to the default route?'
                  )
                ) : (
                  <>
                    <strong className="break-all">{proposed}</strong>
                    {voice && ' · ' + voice.providerVoice}
                    <p>
                      {fr
                        ? 'Cette vérification peut entraîner des frais. Le changement ne sera appliqué que si les tests réussissent.'
                        : 'Checks may incur provider charges. The change goes live only if all checks pass.'}
                    </p>
                  </>
                )}
              </Notice>
              <div className="flex flex-wrap gap-2">
                <Button variant="primary" loading={busy} onClick={() => void submit()}>
                  {confirm === 'restore' ? reset : fr ? 'Tester et appliquer' : 'Test and apply'}
                </Button>
                <Button disabled={busy} onClick={() => setConfirm(null)}>
                  {fr ? 'Annuler' : 'Cancel'}
                </Button>
              </div>
            </div>
          ) : (
            <div className="flex flex-wrap gap-2">
              <Button
                variant="primary"
                disabled={!valid || !changed}
                onClick={() => setConfirm('apply')}
              >
                {fr ? 'Vérifier la modification' : 'Review change'}
              </Button>
              {saved?.enabled && (
                <Button icon={<RotateCcw size={15} />} onClick={() => setConfirm('restore')}>
                  {reset}
                </Button>
              )}
            </div>
          )}
        </div>
      </Card>
    </div>
  );
}

export function Models({ purpose, onSelect }: GroupProps) {
  const { locale } = useI18n();
  const fr = locale === 'fr';
  const [data, setData] = useState<ModelsListResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [query, setQuery] = useState('');
  const [selected, setSelected] = useState<Route | null>(null);
  const [updated, setUpdated] = useState(false);
  const load = useCallback(async () => {
    setLoading(true);
    setError('');
    try {
      setData(await browserApi().call('adminModelsList', { query: { purpose } }));
    } catch (e) {
      setData(null);
      setError(failure(e));
    } finally {
      setLoading(false);
    }
  }, [purpose]);
  useEffect(() => {
    const timer = setTimeout(() => void load(), 0);
    return () => clearTimeout(timer);
  }, [load]);
  const rows = useMemo(() => (data ? routesFor(data) : []), [data]);
  if (data && selected)
    return (
      <ModelEditor
        purpose={purpose}
        data={data}
        route={selected}
        close={() => setSelected(null)}
        done={async () => {
          setUpdated(true);
          setSelected(null);
          await load();
        }}
      />
    );
  const variants = rows.filter((r) => r.active.targetVariety || r.active.sourceLanguage);
  const filtered = rows.filter(({ active: p }) =>
    [taskName(p.task, purpose, fr), p.task, p.targetVariety, p.primaryModel, ...p.fallbackModels]
      .join(' ')
      .toLowerCase()
      .includes(query.trim().toLowerCase()),
  );
  return (
    <div className="space-y-5">
      <PageHeader
        title={fr ? 'Modèles IA' : 'AI models'}
        description={
          fr
            ? 'Les deux groupes sont indépendants. Les choix par langue ont priorité dans chaque groupe.'
            : 'Each group has independent settings. Language-specific choices take priority within that group.'
        }
        actions={
          <Button loading={loading} onClick={() => void load()}>
            {fr ? 'Actualiser' : 'Refresh'}
          </Button>
        }
      />
      <ModelGroups purpose={purpose} onSelect={onSelect} />
      {error && <Notice tone="error">{error}</Notice>}
      {updated && !error && (
        <Notice tone="success">
          {purpose === 'development'
            ? fr
              ? 'Modification enregistrée pour les prochaines générations.'
              : 'Saved for future content generation.'
            : fr
              ? 'Modification enregistrée. La mise à jour peut prendre une minute.'
              : 'Change saved. Allow a minute for the new configuration to reach all API servers.'}
        </Notice>
      )}
      {data && (
        <>
          <Input
            aria-label={fr ? 'Rechercher un modèle' : 'Search models'}
            placeholder={
              fr
                ? 'Rechercher une tâche, une langue ou un modèle'
                : 'Search by task, language or model'
            }
            value={query}
            onChange={(e) => setQuery(e.target.value)}
          />
          {!filtered.length && <p>{fr ? 'Aucun résultat.' : 'No matching models.'}</p>}
          {[false, true].map((scoped) => {
            const visible = filtered.filter((r) => variants.includes(r) === scoped);
            return visible.length ? (
              <Card
                key={String(scoped)}
                title={
                  scoped
                    ? fr
                      ? 'Par langue'
                      : 'Language-specific routes'
                    : fr
                      ? 'Par défaut'
                      : 'Global routes'
                }
              >
                {visible.map((route) => {
                  const p = route.active;
                  const speech = p.task === 'speech_synthesis' && purpose === 'learner';
                  const editable =
                    p.provider === 'openrouter' && p.task !== 'transcription_alignment';
                  const active =
                    speech && !p.targetVariety
                      ? fr
                        ? 'Par langue'
                        : 'By language'
                      : p.task === 'speech_recognition' && !route.stored?.enabled
                        ? fr
                          ? 'Modèles par langue'
                          : 'Language-specific defaults'
                        : p.primaryModel;
                  return (
                    <div
                      key={key(p)}
                      className="flex flex-wrap items-center justify-between gap-3 border-b border-border py-4 last:border-none"
                    >
                      <div className="min-w-0 flex-1 basis-52 space-y-1">
                        <div className="flex flex-wrap items-center gap-2">
                          <strong>{taskName(p.task, purpose, fr)}</strong>
                          {p.targetVariety && (
                            <span className="rounded bg-accent-soft px-2 py-0.5 text-xs font-semibold text-accent-text">
                              {p.targetVariety}
                            </span>
                          )}
                          {p.sourceLanguage && <span>{p.sourceLanguage}</span>}
                          {route.stored?.enabled && (
                            <span className="inline-flex items-center gap-1 text-xs text-success">
                              <Check size={13} />
                              {fr ? 'Personnalisé' : 'Override'}
                            </span>
                          )}
                        </div>
                        <div className="break-all font-mono text-sm">{active}</div>
                        {active === p.primaryModel && p.fallbackModels.length > 0 && (
                          <div className="break-words text-xs text-fg-muted">
                            {fr ? 'Secours' : 'Fallbacks'} · {p.fallbackModels.join(' → ')}
                          </div>
                        )}
                      </div>
                      {editable ? (
                        <Button
                          disabled={loading}
                          onClick={() => {
                            setSelected(route);
                            setUpdated(false);
                            window.scrollTo({ top: 0 });
                          }}
                        >
                          {fr ? 'Modifier' : 'Change model'}
                        </Button>
                      ) : (
                        <span className="text-xs text-fg-muted">
                          {fr ? 'Géré par le service' : 'Service managed'}
                        </span>
                      )}
                    </div>
                  );
                })}
              </Card>
            ) : null;
          })}
        </>
      )}
    </div>
  );
}
