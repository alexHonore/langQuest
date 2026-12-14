import { useMemo, useState } from 'react';
import {
  BookOpen,
  Calculator,
  Check,
  CircleHelp,
  MessageCircle,
  Mic,
  RefreshCw,
} from 'lucide-react';
import type {
  StudioAudioCourse,
  StudioAudioEstimate,
  StudioAudioPart,
  StudioAudioSelection,
} from '@langquest/contracts';
import { useI18n } from '@/src/lib/i18n/client';
import { Button, Card, Input, Notice } from '@/src/components/ui';
import { browserLongApi } from '@/src/lib/api-browser';
import { describeApiError } from '@/src/lib/api';

const types = [
  { id: 'narration', en: 'Narration', fr: 'Narration', Icon: Mic },
  { id: 'questions', en: 'Spoken questions', fr: 'Questions orales', Icon: CircleHelp },
  { id: 'dialogue', en: 'Dialogue', fr: 'Dialogues', Icon: MessageCircle },
] as const;
export const lessonsLabel = (count: number, fr: boolean) =>
  count + ' ' + (fr ? 'leçon' : 'lesson') + (count === 1 ? '' : 's');
const toggle = <T,>(values: T[], v: T) =>
  values.includes(v) ? values.filter((i) => i !== v) : [...values, v];
export function usd(amount: number, fr: boolean) {
  return new Intl.NumberFormat(fr ? 'fr-FR' : 'en-US', {
    style: 'currency',
    currency: 'USD',
    minimumFractionDigits: 2,
    maximumFractionDigits: amount < 1 ? 6 : 4,
  }).format(amount);
}

type Choice = { id: string; name: string; detail: string };
function Picker({
  label,
  items,
  checked,
  onChange,
  placeholder,
}: {
  label: string;
  items: Choice[];
  checked: string[];
  onChange: (value: string[]) => void;
  placeholder: string;
}) {
  const fr = useI18n().locale === 'fr';
  const [query, setQuery] = useState('');
  const [onlySelected, setOnlySelected] = useState(false);
  const [visible, setVisible] = useState(60);
  const filtered = items.filter(
    (i) =>
      (!onlySelected || !checked.length || checked.includes(i.id)) &&
      (i.name + ' ' + i.detail).toLowerCase().includes(query.toLowerCase().trim()),
  );
  return (
    <section className="min-w-0 space-y-2">
      <div className="flex flex-wrap items-center justify-between gap-1">
        <h3 className="text-sm font-semibold">
          {label} <span className="audio-count">{checked.length}</span>
        </h3>
        <div className="flex gap-3 text-xs font-medium text-accent-text">
          <button
            type="button"
            disabled={!filtered.length}
            onClick={() => onChange([...new Set([...checked, ...filtered.map((i) => i.id)])])}
          >
            {fr ? 'Tout cocher' : 'Select all'} ({filtered.length})
          </button>
          <button
            type="button"
            disabled={!checked.length}
            className="disabled:opacity-40"
            onClick={() => {
              onChange([]);
              setOnlySelected(false);
            }}
          >
            {fr ? 'Effacer' : 'Clear'}
          </button>
        </div>
      </div>
      <Input
        type="search"
        aria-label={placeholder}
        placeholder={placeholder}
        value={query}
        onChange={(e) => {
          setQuery(e.target.value);
          setVisible(60);
        }}
      />
      <div role="group" aria-label={label} className="audio-list" key={query}>
        {filtered.slice(0, visible).map((i) => (
          <label key={i.id} className="audio-row">
            <input
              type="checkbox"
              checked={checked.includes(i.id)}
              onChange={() => onChange(toggle(checked, i.id))}
            />
            <span className="min-w-0">
              <span className="block font-medium">{i.name}</span>
              <span className="text-xs text-fg-muted">{i.detail}</span>
            </span>
          </label>
        ))}
        {visible < filtered.length && (
          <Button variant="ghost" onClick={() => setVisible((v) => v + 100)}>
            {fr ? 'Voir la suite' : 'Show more'}
          </Button>
        )}
        {!filtered.length && (
          <p className="p-4 text-sm text-fg-muted">{fr ? 'Aucun résultat' : 'No matches'}</p>
        )}
      </div>
      {!!checked.length && (
        <button
          type="button"
          className="text-xs font-medium text-accent-text"
          onClick={() => setOnlySelected(!onlySelected)}
        >
          {onlySelected
            ? fr
              ? 'Tout afficher'
              : 'Show all'
            : fr
              ? 'Afficher la sélection'
              : 'Show selected'}
        </button>
      )}
    </section>
  );
}

export function AudioSelection({
  courses,
  canGenerate,
  starting,
  onStart,
}: {
  courses: StudioAudioCourse[];
  canGenerate: boolean;
  starting: boolean;
  onStart: (selection: StudioAudioSelection, digest: string) => void;
}) {
  const fr = useI18n().locale === 'fr';
  const lang = fr ? 'fr' : 'en';
  const [targets, setTargets] = useState<string[]>([]);
  const [lessons, setLessons] = useState<string[]>([]);
  const [sources, setSources] = useState<StudioAudioSelection['sources']>([lang]);
  const [parts, setParts] = useState<StudioAudioPart[]>(['narration', 'questions', 'dialogue']);
  const [mode, setMode] = useState<StudioAudioSelection['mode']>('missing');
  const [limit, setLimit] = useState('');
  const [quote, setQuote] = useState<StudioAudioEstimate | null>(null);
  const [confirmed, setConfirmed] = useState(false);
  const [estimating, setEstimating] = useState(false);
  const [error, setError] = useState('');
  const choices = useMemo(
    () => [...courses].sort((a, b) => a.names[lang].localeCompare(b.names[lang], lang)),
    [courses, lang],
  );
  const filtered = choices.filter((c) => !targets.length || targets.includes(c.id));
  const active = filtered.filter((c) =>
    lessons.length ? c.lessons.some((l) => lessons.includes(l.id)) : targets.length,
  );
  const courseRows = choices.map((c) => ({
    id: c.id,
    name: c.names[lang],
    detail: lessonsLabel(c.lessons.length, fr) + ' · ' + c.sources.join(' / ').toUpperCase(),
  }));
  const lessonRows = filtered.flatMap((c) =>
    c.lessons.map((l) => ({
      id: l.id,
      name: l.en && l.fr ? l[lang] : l.en || l.fr,
      detail:
        c.names[lang] + ' · ' + 'Ch. ' + l.chapter + ' · ' + (fr ? 'Leçon ' : 'Lesson ') + l.number,
    })),
  );
  const spoken = parts.some((p) => p !== 'dialogue');
  const selection: StudioAudioSelection = {
    courses: active.map((c) => c.id),
    lessons,
    sources: spoken ? sources : [],
    mode,
    parts,
    limit: limit === '' ? null : Number(limit),
  };
  const eligible = active.filter(
    (c) => parts.includes('dialogue') || sources.some((s) => c.sources.includes(s)),
  );
  const valid =
    !!eligible.length &&
    !!parts.length &&
    (!spoken || !!sources.length) &&
    (limit === '' || (/^[1-9]\d*$/.test(limit) && Number(limit) <= 100000));
  const lessonCount = lessons.length || active.reduce((n, c) => n + c.lessons.length, 0);
  const overBudget =
    quote &&
    ((quote.remainingUsd !== null && quote.estimateUsd > quote.remainingUsd) ||
      (quote.remainingCalls !== null && quote.clips > quote.remainingCalls));
  function reset() {
    setQuote(null);
    setConfirmed(false);
    setError('');
  }
  async function estimate() {
    reset();
    setEstimating(true);
    try {
      setQuote(await browserLongApi().call('adminCourseAudioEstimate', { body: selection }));
    } catch (err) {
      setError(describeApiError(err).message);
    } finally {
      setEstimating(false);
    }
  }
  const regen = mode === 'regenerate';
  return (
    <fieldset disabled={estimating || starting} className="audio-layout">
      <div className="min-w-0 space-y-4">
        <Card
          title={
            <>
              <BookOpen size={16} />
              {fr ? 'Cours et leçons' : 'Courses and lessons'}
            </>
          }
        >
          <div className="grid gap-4 sm:grid-cols-[minmax(0,0.85fr)_minmax(0,1.15fr)]">
            <Picker
              label={fr ? 'Langues étudiées' : 'Course languages'}
              items={courseRows}
              checked={targets}
              placeholder={fr ? 'Chercher une langue' : 'Find a language'}
              onChange={(ids) => {
                reset();
                setTargets(ids);
                setLessons(
                  ids.length
                    ? lessons.filter((id) =>
                        courses.some(
                          (c) => ids.includes(c.id) && c.lessons.some((l) => l.id === id),
                        ),
                      )
                    : [],
                );
              }}
            />
            <Picker
              label={fr ? 'Leçons' : 'Lessons'}
              items={lessonRows}
              checked={lessons}
              onChange={(ids) => {
                reset();
                setLessons(ids);
              }}
              placeholder={fr ? 'Chercher une leçon ou une langue' : 'Find a lesson or language'}
            />
          </div>
          <p className="mt-3 text-sm text-fg-muted">
            {lessons.length
              ? fr
                ? 'Seules les leçons cochées sont incluses.'
                : 'Only the checked lessons are included.'
              : fr
                ? 'Choisissez une langue pour inclure tout le cours, ou cochez des leçons individuelles.'
                : 'Choose a language for the whole course, or check individual lessons across courses.'}
          </p>
        </Card>
        <Card title={fr ? 'Enregistrements' : 'Recordings'}>
          <div className="grid gap-2 sm:grid-cols-3">
            {types.map(({ id, Icon, ...labels }) => (
              <button
                key={id}
                type="button"
                className="audio-kind"
                aria-pressed={parts.includes(id)}
                onClick={() => {
                  reset();
                  setParts(toggle(parts, id));
                }}
              >
                <Icon size={17} />
                {labels[lang]}
                {parts.includes(id) && <Check className="ml-auto" size={15} />}
              </button>
            ))}
          </div>
          {spoken && (
            <div className="mt-4 flex flex-wrap items-center gap-2">
              <span className="mr-2 font-medium">
                {fr ? 'Langues des consignes' : 'Instruction languages'}
              </span>
              {(['en', 'fr'] as const).map((l) => (
                <button
                  key={l}
                  type="button"
                  className="audio-kind"
                  aria-pressed={sources.includes(l)}
                  onClick={() => {
                    reset();
                    setSources(toggle(sources, l));
                  }}
                >
                  {l === 'en' ? (fr ? 'Anglais' : 'English') : fr ? 'Français' : 'French'}
                  {sources.includes(l) && <Check size={14} />}
                </button>
              ))}
            </div>
          )}
          <p className="mt-2 text-xs text-fg-muted">
            {fr
              ? 'Les dialogues utilisent la langue du cours. La narration et les questions utilisent les langues de consigne disponibles pour chaque cours.'
              : 'Dialogue uses the course language. Narration and questions use the selected instruction languages where available.'}
          </p>
          {spoken && active.some((c) => !sources.some((s) => c.sources.includes(s))) && (
            <p className="mt-2 text-sm text-warning">
              {fr
                ? 'Aucune consigne dans les langues choisies pour '
                : 'No matching instruction language for '}
              {active
                .filter((c) => !sources.some((s) => c.sources.includes(s)))
                .map((c) => c.names[lang])
                .join(', ')}
              .
            </p>
          )}
        </Card>
      </div>
      <aside className="min-w-0 space-y-3">
        <Card
          title={fr ? 'Lot de génération' : 'Generation batch'}
          actions={
            <span className="text-xs text-fg-muted">
              {active.length} {fr ? 'cours' : active.length === 1 ? 'course' : 'courses'} ·{' '}
              {lessonsLabel(lessonCount, fr)}
            </span>
          }
        >
          <div className="space-y-3">
            <div className="audio-mode">
              {(['missing', 'regenerate'] as const).map((m) => (
                <button
                  type="button"
                  key={m}
                  aria-pressed={mode === m}
                  onClick={() => {
                    reset();
                    setMode(m);
                  }}
                >
                  {m === 'missing'
                    ? fr
                      ? 'Manquants'
                      : 'Missing only'
                    : fr
                      ? 'Régénérer'
                      : 'Regenerate'}
                </button>
              ))}
            </div>
            {regen ? (
              <Notice tone="warning">
                {fr
                  ? 'Inclut les clips déjà enregistrés. La publication remplacera aussi les phrases partagées entre leçons du même cours.'
                  : 'Includes existing clips. Publishing also replaces shared phrases in other lessons of the same course.'}
              </Notice>
            ) : (
              <p className="text-sm text-fg-muted">
                {fr
                  ? 'Les clips publiés ou enregistrés pendant les cours sont ignorés.'
                  : 'Skips published clips and audio already saved during lessons.'}
              </p>
            )}
            <label className="flex items-center justify-between gap-2 text-sm">
              <span>{fr ? 'Clips maximum' : 'Maximum clips'}</span>
              <Input
                type="number"
                className="max-w-28"
                min={1}
                max={100000}
                value={limit}
                placeholder={fr ? 'Tous' : 'All'}
                onChange={(e) => {
                  reset();
                  setLimit(e.target.value);
                }}
              />
            </label>
            <Button
              loading={estimating}
              disabled={!valid}
              variant={quote ? 'secondary' : 'primary'}
              className="w-full justify-center"
              icon={quote ? <RefreshCw size={15} /> : <Calculator size={15} />}
              onClick={estimate}
            >
              {quote
                ? fr
                  ? 'Recalculer'
                  : 'Recalculate'
                : fr
                  ? 'Estimer le coût'
                  : 'Estimate cost'}
            </Button>
            {error && <Notice tone="error">{error}</Notice>}
            {quote ? (
              <section className="space-y-3 border-t border-border pt-3 text-sm" aria-live="polite">
                <div className="flex flex-wrap items-baseline justify-between gap-2">
                  <strong className="text-2xl tabular-nums">{usd(quote.estimateUsd, fr)}</strong>
                  <strong className="text-accent-text">
                    {quote.clips} {quote.clips === 1 ? 'clip' : 'clips'}
                  </strong>
                </div>
                <dl className="space-y-1 tabular-nums">
                  {types.map((t) => (
                    <div key={t.id} className="flex justify-between">
                      <dt>{t[lang]}</dt>
                      <dd>{quote.counts[t.id]}</dd>
                    </div>
                  ))}
                  <div className="flex justify-between border-t border-border pt-2 text-fg-muted">
                    <dt>{fr ? 'Clips existants dans la sélection' : 'Existing in selection'}</dt>
                    <dd>
                      {quote.existing} / {quote.unique}
                    </dd>
                  </div>
                  <div className="flex justify-between text-fg-muted">
                    <dt>{fr ? 'Répétitions regroupées' : 'Repeats combined'}</dt>
                    <dd>{quote.duplicates}</dd>
                  </div>
                  {quote.remainingUsd !== null && (
                    <div className="flex justify-between">
                      <dt>{fr ? 'Budget global restant' : 'Global budget left'}</dt>
                      <dd>{usd(quote.remainingUsd, fr)}</dd>
                    </div>
                  )}
                  {quote.remainingCalls !== null && (
                    <div className="flex justify-between">
                      <dt>{fr ? 'Appels restants' : 'Global calls left'}</dt>
                      <dd>{quote.remainingCalls}</dd>
                    </div>
                  )}
                </dl>
                <div className="rounded-md bg-surface-muted p-3 text-xs text-fg-muted">
                  <div className="mb-1 break-all font-medium text-fg">{quote.model}</div>
                  {fr
                    ? 'Estimation selon le texte et la durée prévue. La facture peut varier.'
                    : 'Estimated from text and expected speech length. Actual cost can vary.'}
                </div>
                {!!quote.examples.length && (
                  <details>
                    <summary className="cursor-pointer font-medium">
                      {fr ? 'Exemples de texte' : 'Sample text'}
                    </summary>
                    <ul className="mt-2 list-disc space-y-1 pl-4 text-fg-muted">
                      {quote.examples.map((t, i) => (
                        <li key={i}>{t}</li>
                      ))}
                    </ul>
                  </details>
                )}
                {!quote.clips ? (
                  <Notice tone="success">
                    {fr ? 'Aucun clip à générer.' : 'No clips need generating.'}
                  </Notice>
                ) : overBudget ? (
                  <Notice tone="error">
                    {fr
                      ? 'Limite globale dépassée. Réduisez le lot.'
                      : 'Over the global limit. Reduce the batch size.'}
                  </Notice>
                ) : (
                  canGenerate && (
                    <>
                      <label className="flex items-start gap-2">
                        <input
                          type="checkbox"
                          className="mt-1"
                          checked={confirmed}
                          onChange={(e) => setConfirmed(e.target.checked)}
                        />
                        <span>
                          {fr
                            ? 'J’approuve la génération payante au coût estimé de '
                            : 'I approve paid generation at an estimated '}
                          {usd(quote.estimateUsd, fr)}.
                        </span>
                      </label>
                      <Button
                        className="w-full justify-center"
                        variant="primary"
                        disabled={!confirmed}
                        loading={starting}
                        onClick={() => onStart(selection, quote.digest)}
                      >
                        {regen ? (fr ? 'Régénérer' : 'Regenerate') : fr ? 'Générer' : 'Generate'}{' '}
                        {quote.clips} {quote.clips === 1 ? 'clip' : 'clips'}
                      </Button>
                    </>
                  )
                )}
              </section>
            ) : (
              <p className="text-xs text-fg-muted">
                {fr
                  ? 'L’estimation est gratuite. Vous pourrez écouter les clips avant publication.'
                  : 'Estimates are free. You can listen before publishing.'}
              </p>
            )}
          </div>
        </Card>
        <p className="px-1 text-xs text-fg-muted">
          {fr
            ? 'Création de contenu · Budget global uniquement. Les limites des élèves et des appareils restent inchangées.'
            : 'Content creation uses the global budget. Learner and device limits stay unchanged.'}
        </p>
      </aside>
    </fieldset>
  );
}
