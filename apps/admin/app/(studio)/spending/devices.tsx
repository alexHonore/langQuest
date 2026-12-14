'use client';
import { useState, type ReactNode } from 'react';
import {
  ArrowLeft,
  ChevronRight,
  LockKeyhole,
  Monitor,
  Smartphone,
  UnlockKeyhole,
} from 'lucide-react';
import { spendStatus, type SpendingReport } from '@langquest/contracts';
import { Button, Card, Input, Notice, PageHeader, Stat } from '@/src/components/ui';
import { useI18n } from '@/src/lib/i18n/client';
import { browserApi } from '@/src/lib/api-browser';
import { describeApiError } from '@/src/lib/api';
import { DailyGraph, DeviceGraphs, usd } from './device-graphs';

type Device = SpendingReport['devices'][number];
type Props = {
  report: SpendingReport;
  names: Map<string, string>;
  id: string | null;
  select: (id: string | null) => void;
  refresh: () => Promise<void>;
  busy: boolean;
  adjust: () => void;
  editor: ReactNode;
};
export function DeviceDirectory({
  report,
  names,
  id,
  select,
  refresh,
  busy,
  adjust,
  editor,
}: Props) {
  const { locale, t } = useI18n();
  const fr = locale === 'fr';
  const money = (v: number) => usd(v, locale);
  const [query, setQuery] = useState('');
  const [filter, setFilter] = useState<'all' | 'blocked' | 'active'>('all');
  const [pending, setPending] = useState<Device | null>(null);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState('');
  const device = report.devices.find((d) => d.id === id);
  const people = new Map(report.users.map((u) => [u.id, u.name || u.id.slice(0, 8)]));
  const rule = (d: Device) => report.policy.devices[d.id] ?? report.policy.device;
  const action = (d: Device) =>
    d.blocked
      ? fr
        ? 'Débloquer cet appareil'
        : 'Unblock device'
      : fr
        ? 'Bloquer cet appareil'
        : 'Block device';
  const platform = (d: Device) =>
    d.platform === 'tester'
      ? fr
        ? 'Compte de test'
        : 'Tester device'
      : d.platform === 'unknown'
        ? fr
          ? 'Appareil inconnu'
          : 'Unknown device'
        : d.platform;
  const status = (d: Device) => {
    const value = spendStatus(d.usd, rule(d), d.requests);
    const label = d.blocked
      ? fr
        ? 'Bloqué'
        : 'Blocked'
      : value === 'paused'
        ? fr
          ? 'Limite atteinte'
          : 'Limit reached'
        : value === 'alert'
          ? fr
            ? 'Alerte'
            : 'Alert'
          : d.requests
            ? fr
              ? 'Actif'
              : 'Active'
            : fr
              ? 'Aucune activité'
              : 'No activity';
    return (
      <span
        className={
          'text-xs font-semibold ' +
          (d.blocked
            ? 'text-error'
            : value !== 'ok'
              ? 'text-warning'
              : d.requests
                ? 'text-success'
                : 'text-fg-muted')
        }
      >
        {label}
      </span>
    );
  };
  function go(target: string | null) {
    setPending(null);
    setError('');
    select(target);
    window.scrollTo({ top: 0 });
  }
  async function apply() {
    if (!pending || saving || id !== pending.id) return;
    setSaving(true);
    setError('');
    try {
      await browserApi().call('adminDeviceAccess', {
        params: { deviceId: pending.id },
        body: { blocked: !pending.blocked, revision: pending.accessRevision },
      });
      setPending(null);
      await refresh();
    } catch (e) {
      setError(describeApiError(e).message);
      setPending(null);
    } finally {
      setSaving(false);
    }
  }
  const refreshButton = (
    <Button
      disabled={busy || saving || !!editor || !!pending}
      loading={busy}
      onClick={() => void refresh()}
    >
      {t('admin.ui.spend.refresh')}
    </Button>
  );
  const visible = report.devices.filter(
    (d) =>
      (filter === 'all' || (filter === 'blocked' ? d.blocked : d.requests > 0)) &&
      [names.get(d.id), d.id, platform(d), ...d.accounts.flatMap((a) => [a.id, people.get(a.id)])]
        .join(' ')
        .toLowerCase()
        .includes(query.trim().toLowerCase()),
  );
  const date = (d: Device) =>
    d.lastRequestAt
      ? new Date(d.lastRequestAt).toLocaleString(locale, {
          dateStyle: 'medium',
          timeStyle: 'short',
          timeZone: 'UTC',
        }) + ' UTC'
      : '—';
  const heading = fr ? 'Appareils' : 'Devices';
  if (!device)
    return (
      <div className="space-y-5">
        <PageHeader
          title={heading}
          description={report.month + ' · UTC · ' + t('admin.ui.spend.estimate')}
          actions={refreshButton}
        />
        {id && (
          <Notice tone="warning">
            {fr ? 'Cet appareil est introuvable.' : 'This device is no longer available.'}
          </Notice>
        )}
        <DeviceGraphs report={report} names={names} select={go} />
        <Card title={heading + ' · ' + report.devices.length}>
          <div className="mb-4 flex flex-wrap gap-2">
            <Input
              className="min-w-0 flex-1 basis-56"
              aria-label={t('admin.ui.spend.search')}
              placeholder={t('admin.ui.spend.search')}
              value={query}
              onChange={(e) => setQuery(e.target.value)}
            />
            {(['all', 'active', 'blocked'] as const).map((f) => (
              <Button
                key={f}
                variant={filter === f ? 'primary' : 'secondary'}
                aria-pressed={filter === f}
                size="sm"
                onClick={() => setFilter(f)}
              >
                {f === 'all'
                  ? fr
                    ? 'Tous'
                    : 'All'
                  : f === 'active'
                    ? fr
                      ? 'Avec activité'
                      : 'With activity'
                    : fr
                      ? 'Bloqués'
                      : 'Blocked'}
              </Button>
            ))}
          </div>
          {!visible.length && <p role="status">{t('admin.ui.spend.empty')}</p>}
          {visible.map((d) => {
            const Icon = /ios|android/i.test(d.platform) ? Smartphone : Monitor;
            return (
              <button
                type="button"
                key={d.id}
                onClick={() => go(d.id)}
                className="flex w-full items-center gap-3 border-b border-border py-3 text-left last:border-none hover:bg-surface-muted"
              >
                <span className="hidden rounded-lg bg-accent-soft p-2 text-accent-text sm:inline-flex">
                  <Icon size={20} />
                </span>
                <span className="flex min-w-0 flex-1 flex-col gap-0.5">
                  <span className="font-semibold text-accent-text">{names.get(d.id)}</span>
                  <span className="text-xs text-fg-muted">
                    {platform(d)} · {d.id.slice(0, 8)}
                  </span>
                  {status(d)}
                </span>
                <span className="hidden flex-1 text-xs text-fg-muted md:block">{date(d)}</span>
                <span className="flex flex-col text-right tabular-nums">
                  <strong>{money(d.usd)}</strong>
                  <span className="text-xs text-fg-muted">
                    {d.requests} {fr ? 'requêtes' : 'requests'}
                  </span>
                </span>
                <ChevronRight size={16} />
              </button>
            );
          })}
        </Card>
        <p className="text-xs text-fg-muted">
          {fr
            ? 'Les comptes de test représentent chacun une activation par code. Les autres identifiants correspondent à une installation ou à une session.'
            : 'Each tester device represents one passcode activation. Other devices are identified by an installation or a sign-in session.'}
        </p>
      </div>
    );
  const limit = rule(device);
  const name = names.get(device.id);
  const cap = limit.capUsd == null ? '—' : money(limit.capUsd);
  return (
    <div className="space-y-5">
      <Button
        variant="ghost"
        disabled={saving || !!editor}
        onClick={() => go(null)}
        icon={<ArrowLeft size={15} />}
      >
        {heading}
      </Button>
      <PageHeader
        title={name}
        description={
          <>
            {platform(device)} · {report.month} · UTC · {status(device)}
          </>
        }
        actions={
          <>
            {refreshButton}
            {report.canEdit && (
              <>
                <Button disabled={busy || !!pending || saving || !!editor} onClick={adjust}>
                  {fr ? 'Modifier les limites' : 'Adjust limits'}
                </Button>
                <Button
                  disabled={busy || saving || !!pending || !!editor}
                  icon={device.blocked ? <UnlockKeyhole size={15} /> : <LockKeyhole size={15} />}
                  variant={device.blocked ? 'primary' : 'danger'}
                  onClick={() => {
                    setError('');
                    setPending(device);
                  }}
                >
                  {action(device)}
                </Button>
              </>
            )}
          </>
        }
      />
      <div className="flex flex-wrap justify-between gap-2 text-xs text-fg-muted">
        <span className="select-all break-all font-mono">{device.id}</span>
        <span>
          {fr ? 'Dernière requête' : 'Last request'} · {date(device)}
        </span>
      </div>
      {error && <Notice tone="error">{error}</Notice>}
      {pending && (
        <Card title={action(pending) + ' · ' + name}>
          <p>
            {pending.blocked
              ? fr
                ? 'Rétablir les services en ligne avec les limites actuelles et le même historique ?'
                : 'Restore online access with the same usage history and limits?'
              : fr
                ? 'Les requêtes en ligne seront refusées. Les leçons hors ligne restent disponibles.'
                : 'This stops signed-in learner requests. Offline lessons remain available. The block stays in place until you remove it.'}
          </p>
          <div className="mt-3 flex flex-wrap gap-2">
            <Button
              variant={pending.blocked ? 'primary' : 'danger'}
              loading={saving}
              onClick={() => void apply()}
            >
              {pending.blocked
                ? fr
                  ? 'Confirmer le déblocage'
                  : 'Confirm unblock'
                : fr
                  ? 'Confirmer le blocage'
                  : 'Confirm block'}
            </Button>
            <Button disabled={saving} onClick={() => setPending(null)}>
              {t('admin.ui.spend.cancel')}
            </Button>
          </div>
        </Card>
      )}
      {editor}
      <div className="grid gap-3 sm:grid-cols-3">
        <Stat
          label={fr ? 'Dépenses estimées' : 'Estimated spend'}
          value={money(device.usd)}
          hint={device.unpriced ? device.unpriced + ' ' + t('admin.ui.spend.unpriced') : undefined}
        />
        <Stat
          label={fr ? 'Requêtes' : 'Requests'}
          value={
            device.requests.toLocaleString(locale) +
            (limit.maxRequests == null ? '' : ' / ' + limit.maxRequests)
          }
        />
        <Stat
          label={t('admin.ui.spend.device')}
          value={cap}
          hint={
            t('admin.ui.spend.alertAt') +
            ' · ' +
            (limit.alertUsd == null ? '—' : money(limit.alertUsd))
          }
        />
      </div>
      <DailyGraph month={report.month} days={device.days} />
      <div className="grid min-w-0 gap-4 lg:grid-cols-2">
        <Card title={fr ? 'Modèles utilisés' : 'Models used'}>
          {!device.models.length && <p>{t('admin.ui.spend.empty')}</p>}
          {device.models.map((m) => (
            <div key={m.model} className="border-b border-border py-2 last:border-none">
              <div className="flex flex-wrap items-center justify-between gap-1">
                <span className="break-all font-medium">{m.model}</span>
                <span className="tabular-nums">{money(m.usd)}</span>
              </div>
              <span className="text-xs text-fg-muted">
                {m.requests} {fr ? 'requêtes' : 'requests'}
              </span>
            </div>
          ))}
        </Card>
        <Card title={t('admin.ui.spend.users')}>
          {!device.accounts.length && <p>{t('admin.ui.spend.empty')}</p>}
          {device.accounts.map((a) => (
            <div key={a.id} className="border-b border-border py-2 last:border-none">
              <div className="flex flex-wrap justify-between gap-1">
                <span className="font-medium">{people.get(a.id)}</span>
                <span className="tabular-nums">{money(a.usd)}</span>
              </div>
              <span className="select-all break-all font-mono text-xs text-fg-muted">{a.id}</span>
            </div>
          ))}
        </Card>
      </div>
    </div>
  );
}
