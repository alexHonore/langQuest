'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  SpendPolicySchema,
  spendStatus,
  type SpendPolicy,
  type SpendRule,
  type SpendingReport,
} from '@langquest/contracts';
import { DeviceDirectory } from './devices';
import { DeviceGraphs } from './device-graphs';
import { deviceLabels } from './device-label';
import { browserApi } from '@/src/lib/api-browser';
import { describeApiError } from '@/src/lib/api';
import { useI18n } from '@/src/lib/i18n/client';
import { Button, Card, Field, Input, Notice, PageHeader, Stat } from '@/src/components/ui';

type Group = 'users' | 'devices';
function useWords() {
  const { locale, t } = useI18n();
  const words = (key: string) => t('admin.ui.spend.' + key);
  const money = (value: number | null) =>
    value === null
      ? words('unlimited')
      : new Intl.NumberFormat(locale, {
          style: 'currency',
          currency: 'USD',
          maximumFractionDigits: 4,
        }).format(value);
  return { words, money, locale };
}

function Amount({
  label,
  value,
  onChange,
}: {
  label: string;
  value: number | null;
  onChange: (v: number | null) => void;
}) {
  const { words } = useWords();
  return (
    <Field label={label}>
      {(id) => (
        <Input
          id={id}
          type="number"
          step="0.01"
          min="0"
          max="1000000"
          inputMode="decimal"
          placeholder={words('none')}
          value={value ?? ''}
          onChange={(e) => onChange(e.target.value === '' ? null : e.target.valueAsNumber)}
        />
      )}
    </Field>
  );
}

function RuleFields({
  name,
  rule,
  set,
}: {
  name: string;
  rule: SpendRule;
  set: (rule: SpendRule) => void;
}) {
  const { words } = useWords();
  return (
    <fieldset className="min-w-0 space-y-2">
      <legend className="break-all font-semibold">{name}</legend>
      <div className="grid grid-cols-2 gap-3">
        <Amount
          label={words('cap')}
          value={rule.capUsd}
          onChange={(capUsd) => set({ ...rule, capUsd })}
        />
        <Amount
          label={words('alertAt')}
          value={rule.alertUsd}
          onChange={(alertUsd) => set({ ...rule, alertUsd })}
        />
      </div>
      <Field label={words('maxRequests')}>
        {(id) => (
          <Input
            id={id}
            type="number"
            min={0}
            max={1000000000}
            step={1}
            inputMode="numeric"
            placeholder={words('none')}
            value={rule.maxRequests ?? ''}
            onChange={(e) =>
              set({ ...rule, maxRequests: e.target.value === '' ? null : e.target.valueAsNumber })
            }
          />
        )}
      </Field>
    </fieldset>
  );
}

// Only notify on transitions. No account names, IDs or amounts on a lock screen.
function DesktopAlerts({ active }: { active: string[] }) {
  const { words } = useWords();
  const [enabled, setEnabled] = useState(false);
  const [unavailable, setUnavailable] = useState(false);
  const last = useRef(new Set<string>());
  const title = 'LangQuest Studio · ' + words('alerts');
  const body = words('newAlert');
  useEffect(() => {
    const changed = active.some((key) => !last.current.has(key));
    last.current = new Set(active);
    if (!changed || !enabled) return;
    try {
      const message = new Notification(title, { body, tag: 'langquest-spend' });
      message.onclick = () => {
        window.focus();
        message.close();
      };
    } catch {
      // Some mobile browsers expose Notification but require a service worker.
      const timer = setTimeout(() => {
        setUnavailable(true);
        setEnabled(false);
      }, 0);
      return () => clearTimeout(timer);
    }
  }, [active, body, enabled, title]);
  if (typeof window === 'undefined' || !('Notification' in window)) return null;
  async function toggle() {
    if (enabled) {
      setEnabled(false);
      return;
    }
    try {
      const ok = (await Notification.requestPermission()) === 'granted';
      setUnavailable(!ok);
      setEnabled(ok);
    } catch {
      setUnavailable(true);
    }
  }
  return (
    <div className="space-y-1">
      <Button size="sm" onClick={() => void toggle()}>
        {words(enabled ? 'notifyOff' : 'notifyOn')}
      </Button>
      {(enabled || unavailable) && (
        <p className="text-xs text-fg-muted" role="status">
          {words(unavailable ? 'notifyError' : 'notifyHelp')}
        </p>
      )}
    </div>
  );
}

export function Spending({
  deviceView = false,
  initialDevice = null,
  onDevice,
}: { deviceView?: boolean; initialDevice?: string | null; onDevice?: (id: string) => void } = {}) {
  const [selected, setSelected] = useState<string | null>(initialDevice);
  const visit = (id: string) => {
    if (onDevice) onDevice(id);
    else {
      setSelected(id);
      window.scrollTo({ top: 0 });
    }
  };
  const { words, money, locale } = useWords();
  const [report, setReport] = useState<SpendingReport | null>(null);
  const [draft, setDraft] = useState<SpendPolicy | null>(null);
  const [group, setGroup] = useState<Group>('users');
  const [editing, setEditing] = useState<string | null>(null);
  const [query, setQuery] = useState('');
  const [onlyAlerts, setOnlyAlerts] = useState(false);
  const [error, setError] = useState('');
  const [saved, setSaved] = useState(false);
  const [busy, setBusy] = useState(false);
  const [updated, setUpdated] = useState<Date | null>(null);
  const seq = useRef(0);
  const invalidate = useCallback(() => {
    seq.current++;
  }, []);
  const editor = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (editing) editor.current?.scrollIntoView({ block: 'start' });
  }, [editing]);
  const refresh = useCallback(async () => {
    const current = ++seq.current;
    setBusy(true);
    try {
      const next = await browserApi().call('adminSpending');
      if (seq.current === current) {
        setReport(next);
        setUpdated(new Date());
        setError('');
      }
    } catch (e) {
      if (seq.current === current) setError(describeApiError(e).message);
    } finally {
      if (seq.current === current) setBusy(false);
    }
  }, []);
  useEffect(() => {
    if (draft) return;
    const first = setTimeout(() => void refresh(), 0);
    const interval = setInterval(() => void refresh(), 60000);
    return () => {
      clearTimeout(first);
      clearInterval(interval);
      invalidate();
    };
  }, [draft, refresh, invalidate]);

  const namesByDevice = useMemo(() => deviceLabels(report?.devices ?? []), [report]);
  const rows = useMemo(() => {
    if (!report) return { users: [], devices: [] };
    const p = report.policy;
    const names = new Map(report.users.map((u) => [u.id, u.name || u.id.slice(0, 8)]));
    const users = report.users.map((u) => ({
      ...u,
      label: u.name || u.id.slice(0, 8),
      detail: u.staff ? 'staff' : '',
      custom: !!p.users[u.id],
      rule: p.users[u.id] ?? p.account,
    }));
    const devices = report.devices.map((d) => ({
      ...d,
      label: namesByDevice.get(d.id) ?? d.platform,
      detail: d.accounts.map(({ id }) => names.get(id) || id).join(', '),
      breakdown: d.accounts.map((account) => ({
        ...account,
        name: names.get(account.id) || account.id,
      })),
      custom: !!p.devices[d.id],
      staff: false,
      rule: p.devices[d.id] ?? p.device,
    }));
    return { users, devices };
  }, [report, namesByDevice]);

  async function save() {
    if (!report || !draft) return;
    setBusy(true);
    setError('');
    try {
      const result = await browserApi().call('adminSpendingPut', {
        body: { policy: draft, revision: report.revision },
      });
      setReport({ ...report, policy: draft, revision: result.revision });
      setSaved(true);
      setEditing(null);
      setDraft(null);
    } catch (e) {
      setError(describeApiError(e).message);
    } finally {
      setBusy(false);
    }
  }

  const title = words('title');
  if (!report)
    return (
      <>
        <PageHeader title={title} />
        {error ? (
          <Notice tone="error">
            {error} <Button onClick={() => void refresh()}>{words('retry')}</Button>
          </Notice>
        ) : (
          <p role="status">{words('loading')}</p>
        )}
      </>
    );
  const requestLabel = (count: number) =>
    count + ' ' + words(count === 1 ? 'requestSingular' : 'requests');
  const p = report.policy;
  const rule = p.global;
  const total = report.totals;
  const globalStatus = spendStatus(total.usd, rule, total.requests);
  const affected = {
    users: rows.users.filter(
      (row) => !row.staff && spendStatus(row.usd, row.rule, row.requests) !== 'ok',
    ),
    devices: rows.devices.filter((row) => spendStatus(row.usd, row.rule, row.requests) !== 'ok'),
  };
  const visible = (onlyAlerts ? affected : rows)[group].filter((row) =>
    [
      row.label,
      row.id,
      row.detail,
      'platform' in row ? row.platform : '',
      ...('accounts' in row ? row.accounts.map((a) => a.id) : []),
    ]
      .join(' ')
      .toLowerCase()
      .includes(query.trim().toLowerCase()),
  );
  const valid = !!draft && SpendPolicySchema.safeParse(draft).success;
  const begin = (id: string | null) => {
    setDraft(p);
    setEditing(id);
    setSaved(false);
    setError('');
  };
  const changeGroup = (next: Group, alerts = false) => {
    setGroup(next);
    setQuery('');
    setOnlyAlerts(alerts);
  };
  const baseRule = group === 'users' ? 'account' : 'device';
  const paid =
    rule.capUsd === null
      ? 0
      : rule.capUsd === 0
        ? 100
        : Math.min(100, (total.usd / rule.capUsd) * 100);
  const controls = (
    <div className="space-y-3">
      {error && <Notice tone="error">{error}</Notice>}
      {!valid && <Notice tone="warning">{words('invalid')}</Notice>}
      <p className="text-xs text-fg-muted">{words('help')}</p>
      <div className="flex flex-wrap gap-2">
        <Button
          variant="primary"
          disabled={!valid || busy}
          loading={busy}
          onClick={() => void save()}
        >
          {words('save')}
        </Button>
        <Button
          disabled={busy}
          onClick={() => {
            setDraft(null);
            setEditing(null);
            setError('');
          }}
        >
          {words('cancel')}
        </Button>
      </div>
    </div>
  );
  const individualEditor =
    draft && editing ? (
      <div className="scroll-mt-20" ref={editor}>
        <Card title={words('exception')}>
          <div className="mb-4 max-w-lg space-y-3">
            <RuleFields
              name={rows[group].find((row) => row.id === editing)?.label + ' · ' + editing}
              rule={draft[group][editing] ?? draft[baseRule]}
              set={(value) =>
                setDraft({ ...draft, [group]: { ...draft[group], [editing]: value } })
              }
            />
            <Button
              size="sm"
              disabled={!draft[group][editing]}
              onClick={() => {
                const next = { ...draft[group] };
                delete next[editing];
                setDraft({ ...draft, [group]: next });
              }}
            >
              {words('reset')}
            </Button>
          </div>
          {controls}
        </Card>
      </div>
    ) : null;
  if (deviceView || selected)
    return (
      <>
        {error && !draft && (
          <Notice tone="error">
            {words('stale')} {error}
          </Notice>
        )}
        {saved && !error && <Notice tone="success">{words('saved')}</Notice>}
        <DeviceDirectory
          report={report}
          names={namesByDevice}
          id={selected}
          select={setSelected}
          busy={busy}
          refresh={refresh}
          adjust={() => {
            setGroup('devices');
            begin(selected);
          }}
          editor={individualEditor}
        />
      </>
    );
  return (
    <div className="space-y-5">
      <PageHeader
        title={title}
        description={report.month + ' · UTC · ' + words('estimate')}
        actions={
          <Button disabled={busy || !!draft} loading={busy} onClick={() => void refresh()}>
            {words('refresh')}
          </Button>
        }
      />
      {error && !draft && (
        <Notice tone="error">
          {words('stale')} {error}
        </Notice>
      )}
      {saved && !error && <Notice tone="success">{words('saved')}</Notice>}
      <div className="grid gap-4 lg:grid-cols-3">
        <Card
          className="lg:col-span-2"
          title={words('global')}
          actions={
            report.canEdit && (
              <Button size="sm" disabled={busy || !!draft} onClick={() => begin(null)}>
                {words('edit')}
              </Button>
            )
          }
        >
          <div className="flex flex-wrap items-baseline gap-2">
            <span className="text-3xl font-semibold tracking-tight tabular-nums">
              {money(total.usd)}
            </span>
            <span className="text-sm text-fg-muted">/ {money(rule.capUsd)}</span>
          </div>
          {rule.capUsd !== null && (
            <div aria-hidden className="mt-3 h-2 overflow-hidden rounded-full bg-border">
              <div
                className={
                  globalStatus === 'paused'
                    ? 'h-full bg-error'
                    : globalStatus === 'alert'
                      ? 'h-full bg-warning'
                      : 'h-full bg-accent'
                }
                style={{ width: paid + '%' }}
              />
            </div>
          )}
          <p className="mt-3 text-xs text-fg-muted">
            {words('alertAt')} · {rule.alertUsd === null ? words('none') : money(rule.alertUsd)} ·{' '}
            {requestLabel(total.requests)}
            {rule.maxRequests != null && ' / ' + rule.maxRequests.toLocaleString(locale)} ·{' '}
            {total.unpriced} {words('unpriced')}
          </p>
        </Card>
        <Card title={words('alerts')}>
          <div aria-live="polite" className="space-y-2">
            {globalStatus !== 'ok' && (
              <Notice tone={globalStatus === 'paused' ? 'error' : 'warning'}>
                {words(globalStatus)} · {words('global')}
              </Notice>
            )}
            {(['users', 'devices'] as const).map((g) => (
              <button
                key={g}
                type="button"
                disabled={!!draft}
                onClick={() => changeGroup(g, true)}
                className="flex w-full items-center justify-between text-left text-sm font-medium text-accent-text hover:underline"
              >
                {words(g)}{' '}
                <span className={affected[g].length ? 'text-warning' : 'text-fg-muted'}>
                  {affected[g].length}
                </span>
              </button>
            ))}
            <p className="text-xs text-fg-muted">
              {draft ? words('frozen') : words('live')} {updated?.toLocaleTimeString(locale)}
            </p>
            <DesktopAlerts
              active={[
                ...(globalStatus === 'ok' ? [] : ['global-' + globalStatus]),
                ...[...affected.users, ...affected.devices].map(
                  (row) => row.id + '-' + spendStatus(row.usd, row.rule, row.requests),
                ),
              ].map((key) => report.month + '-' + key)}
            />
          </div>
        </Card>
      </div>
      {!draft && <DeviceGraphs report={report} names={namesByDevice} select={visit} />}
      {draft && !editing ? (
        <Card title={words('edit')}>
          <div className="grid gap-5 md:grid-cols-3">
            {(['global', 'account', 'device'] as const).map((scope) => (
              <RuleFields
                key={scope}
                name={words(scope)}
                rule={draft[scope]}
                set={(value) => setDraft({ ...draft, [scope]: value })}
              />
            ))}
            <Amount
              label={words('economy')}
              value={draft.economyUsd}
              onChange={(economyUsd) => setDraft({ ...draft, economyUsd })}
            />
          </div>
          <p className="my-4 text-sm text-fg-muted">{words('explain')}</p>
          {controls}
        </Card>
      ) : (
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
          <Stat
            label={words('economy')}
            value={p.economyUsd === null ? words('none') : money(p.economyUsd)}
          />
          <Stat
            label={words('account')}
            value={money(p.account.capUsd)}
            hint={
              words('alertAt') +
              ' · ' +
              (p.account.alertUsd ? money(p.account.alertUsd) : words('none')) +
              (p.account.maxRequests != null ? ' · ' + requestLabel(p.account.maxRequests) : '')
            }
          />
          <Stat
            label={words('device')}
            value={money(p.device.capUsd)}
            hint={
              words('alertAt') +
              ' · ' +
              (p.device.alertUsd ? money(p.device.alertUsd) : words('none')) +
              (p.device.maxRequests != null ? ' · ' + requestLabel(p.device.maxRequests) : '')
            }
          />
        </div>
      )}
      {individualEditor}
      <Card title={words('breakdown')}>
        <div className="mb-4 flex flex-wrap items-center gap-2">
          {(['users', 'devices'] as const).map((g) => (
            <Button
              key={g}
              size="sm"
              disabled={!!draft}
              variant={group === g ? 'primary' : 'secondary'}
              onClick={() => changeGroup(g)}
            >
              {words(g)} · {rows[g].length}
            </Button>
          ))}
          <div className="min-w-48 grow">
            <Input
              aria-label={words('search')}
              placeholder={words('search')}
              value={query}
              onChange={(e) => setQuery(e.target.value)}
            />
          </div>
          <label className="flex items-center gap-2 text-sm">
            <input
              type="checkbox"
              checked={onlyAlerts}
              onChange={(e) => setOnlyAlerts(e.target.checked)}
            />
            {words('only')}
          </label>
        </div>
        {group === 'devices' && (
          <p className="mb-3 text-sm text-fg-muted">
            {words('sessions')}
            <br /> {words('unassigned')} · {money(report.unassigned.usd)} ·{' '}
            {requestLabel(report.unassigned.requests)}
          </p>
        )}
        {!visible.length ? (
          <p className="py-6 text-center text-sm text-fg-muted">{words('empty')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="block w-full text-left text-sm lg:table">
              <thead className="hidden lg:table-header-group">
                <tr className="border-b border-border text-xs text-fg-muted">
                  {[group, 'requestCount', 'spent', 'cap', 'alertAt', 'status'].map((k) => (
                    <th key={k} className="whitespace-nowrap px-2 pb-3 font-medium">
                      {words(k)}
                    </th>
                  ))}
                  <th aria-label={words('edit')} />
                </tr>
              </thead>
              <tbody className="block lg:table-row-group">
                {visible.map((row) => {
                  const status = row.staff ? 'staff' : spendStatus(row.usd, row.rule, row.requests);
                  return (
                    <tr
                      key={row.id}
                      className="grid grid-cols-2 gap-3 border-b border-border py-4 last:border-none lg:table-row lg:py-0"
                    >
                      <td className="col-span-2 min-w-0 lg:max-w-72 lg:px-2 lg:py-3">
                        {'platform' in row ? (
                          <>
                            <button
                              type="button"
                              disabled={!!draft}
                              onClick={() => visit(row.id)}
                              className="text-left font-semibold text-accent-text hover:underline"
                            >
                              {row.label}
                            </button>
                            <div className="text-xs text-fg-muted">
                              {row.platform}
                              {row.blocked && (
                                <span className="text-error">
                                  {' '}
                                  · {locale === 'fr' ? 'Bloqué' : 'Blocked'}
                                </span>
                              )}
                            </div>
                          </>
                        ) : (
                          <div className="break-words font-medium">{row.label}</div>
                        )}
                        <div className="select-all break-all font-mono text-xs text-fg-muted">
                          {row.id}
                        </div>
                        {'breakdown' in row && row.breakdown.length > 0 && (
                          <div
                            className="mt-1 space-y-0.5 text-xs text-fg-muted"
                            aria-label={words('perAccount')}
                          >
                            {row.breakdown.map((a) => (
                              <div key={a.id} className="break-words">
                                {a.name} · {money(a.usd)} · {requestLabel(a.requests)}
                              </div>
                            ))}
                          </div>
                        )}
                      </td>
                      <td className="tabular-nums lg:px-2">
                        <div className="text-xs font-normal text-fg-muted lg:hidden">
                          {words('requestCount')}
                        </div>
                        {row.requests}
                        {!row.staff &&
                          row.rule.maxRequests != null &&
                          ' / ' + row.rule.maxRequests.toLocaleString(locale)}
                      </td>
                      <td className="font-medium tabular-nums lg:px-2">
                        <div className="text-xs font-normal text-fg-muted lg:hidden">
                          {words('spent')}
                        </div>
                        {money(row.usd)}
                      </td>
                      <td className="lg:px-2">
                        <div className="text-xs font-normal text-fg-muted lg:hidden">
                          {words('cap')}
                        </div>
                        {row.staff ? '—' : money(row.rule.capUsd)}
                        {row.custom && (
                          <span className="block text-xs text-accent-text">{words('custom')}</span>
                        )}
                      </td>
                      <td className="lg:px-2">
                        <div className="text-xs font-normal text-fg-muted lg:hidden">
                          {words('alertAt')}
                        </div>
                        {row.staff || row.rule.alertUsd === null ? '—' : money(row.rule.alertUsd)}
                      </td>
                      <td
                        className={
                          'font-medium lg:px-2 ' +
                          (status === 'paused'
                            ? 'text-error'
                            : status === 'alert'
                              ? 'text-warning'
                              : 'text-fg-muted')
                        }
                      >
                        <div className="text-xs font-normal text-fg-muted lg:hidden">
                          {words('status')}
                        </div>
                        {words(status)}
                      </td>
                      <td className="self-center text-right lg:px-2">
                        {report.canEdit && !row.staff && (
                          <Button
                            size="sm"
                            disabled={busy || !!draft}
                            onClick={() => {
                              begin(row.id);
                            }}
                          >
                            {words('editRow')}
                          </Button>
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>
      <p className="text-xs leading-relaxed text-fg-muted">
        {words('explain')} {words('timing')}
      </p>
    </div>
  );
}
