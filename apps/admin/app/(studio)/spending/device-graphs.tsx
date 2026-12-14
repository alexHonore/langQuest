'use client';
import { useState } from 'react';
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import type { SpendingReport } from '@langquest/contracts';
import { Button, Card } from '@/src/components/ui';
import { useI18n } from '@/src/lib/i18n/client';

export function usd(value: number, locale: string) {
  return new Intl.NumberFormat(locale, {
    style: 'currency',
    currency: 'USD',
    minimumFractionDigits: 2,
    maximumFractionDigits: 6,
  }).format(value);
}
type Daily = SpendingReport['days'];
export function DailyGraph({ month, days }: { month: string; days: Daily }) {
  const { locale } = useI18n();
  const fr = locale === 'fr';
  const [metric, setMetric] = useState<'usd' | 'requests'>('usd');
  const now = new Date();
  const byDay = new Map(days.map((d) => [d.date, d]));
  const length =
    month === now.toISOString().slice(0, 7)
      ? now.getUTCDate()
      : new Date(Date.UTC(Number(month.slice(0, 4)), Number(month.slice(5, 7)), 0)).getUTCDate();
  const data = Array.from({ length }, (_, i) => {
    const date = month + '-' + String(i + 1).padStart(2, '0');
    return {
      day: String(i + 1),
      date,
      usd: byDay.get(date)?.usd ?? 0,
      requests: byDay.get(date)?.requests ?? 0,
    };
  });
  const title = fr ? 'Activité quotidienne' : 'Daily activity';
  const amount = fr ? 'Dépenses' : 'Spend';
  const requests = fr ? 'Requêtes' : 'Requests';
  const name = metric === 'usd' ? amount : requests;
  const format = (v: number) => (metric === 'usd' ? usd(v, locale) : v.toLocaleString(locale));
  return (
    <Card
      className="min-w-0"
      title={title}
      actions={
        <div className="flex gap-1">
          {(['usd', 'requests'] as const).map((m) => (
            <Button
              key={m}
              size="sm"
              variant={m === metric ? 'primary' : 'secondary'}
              aria-pressed={metric === m}
              onClick={() => setMetric(m)}
            >
              {m === 'usd' ? amount : requests}
            </Button>
          ))}
        </div>
      }
    >
      <div className="mb-2 text-xs text-fg-muted">
        {month} · UTC ·{' '}
        {metric === 'usd' ? (fr ? 'Coût estimé en USD' : 'Estimated USD') : requests}
      </div>
      {!data.some((row) => row[metric] > 0) ? (
        <p className="my-8 text-center text-fg-muted">
          {metric === 'usd'
            ? fr
              ? 'Aucune dépense facturée ce mois-ci.'
              : 'No priced spending yet this month.'
            : fr
              ? 'Aucune requête ce mois-ci.'
              : 'No requests this month.'}
        </p>
      ) : (
        <div className="h-48 min-w-0 text-xs" aria-label={title}>
          <ResponsiveContainer width="100%" height="100%" minWidth={0}>
            <BarChart data={data} margin={{ top: 6, right: 4, left: -4, bottom: 0 }}>
              <CartesianGrid vertical={false} stroke="var(--border)" strokeDasharray="3 3" />
              <XAxis
                dataKey="day"
                axisLine={false}
                tickLine={false}
                tick={{ fill: 'var(--fg-muted)' }}
                minTickGap={6}
              />
              <YAxis
                width={58}
                allowDecimals={metric === 'usd'}
                axisLine={false}
                tickLine={false}
                tick={{ fill: 'var(--fg-muted)' }}
                tickFormatter={(v: number) =>
                  metric === 'usd' ? '$' + Number(v.toPrecision(2)) : String(v)
                }
              />
              <Tooltip
                cursor={{ fill: 'var(--surface-muted)' }}
                contentStyle={{
                  background: 'var(--surface)',
                  borderColor: 'var(--border)',
                  borderRadius: 12,
                }}
                itemStyle={{ color: 'var(--fg)' }}
                labelFormatter={(d) => month + '-' + String(d).padStart(2, '0') + ' UTC'}
                formatter={(v) => [format(Number(v)), name]}
              />
              <Bar
                dataKey={metric}
                fill={metric === 'usd' ? 'var(--accent)' : 'var(--info)'}
                radius={[5, 5, 0, 0]}
                maxBarSize={44}
                isAnimationActive={false}
              />
            </BarChart>
          </ResponsiveContainer>
        </div>
      )}
      <details className="mt-1 text-xs">
        <summary className="cursor-pointer text-fg-muted">
          {fr ? 'Tableau par jour' : 'Daily breakdown'}
        </summary>
        <table className="mt-2 w-full text-right tabular-nums">
          <thead>
            <tr>
              <th className="text-left">UTC</th>
              <th>{requests}</th>
              <th>{amount}</th>
            </tr>
          </thead>
          <tbody>
            {data.map((d) => (
              <tr key={d.date}>
                <td className="text-left">{d.date}</td>
                <td>{d.requests}</td>
                <td>{usd(d.usd, locale)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </details>
    </Card>
  );
}

export function DeviceGraphs({
  report,
  names,
  select,
}: {
  report: SpendingReport;
  names: Map<string, string>;
  select: (id: string) => void;
}) {
  const { locale } = useI18n();
  const fr = locale === 'fr';
  const ranked = report.devices
    .filter((d) => d.usd > 0)
    .sort((a, b) => b.usd - a.usd)
    .slice(0, 5);
  return (
    <div className="grid min-w-0 gap-4 lg:grid-cols-2">
      <DailyGraph days={report.days} month={report.month} />
      <Card title={fr ? 'Dépenses par appareil' : 'Spending by device'}>
        <div className="mb-2 text-xs text-fg-muted">
          {fr ? 'Les cinq montants les plus élevés' : 'Top five by estimated spend'} ·{' '}
          {report.month}
        </div>
        {!ranked.length && (
          <p className="my-8 text-center text-fg-muted">
            {fr
              ? 'Aucune dépense liée à un appareil.'
              : 'No priced requests linked to a device yet.'}
          </p>
        )}
        {ranked.map((d) => (
          <button
            key={d.id}
            type="button"
            onClick={() => select(d.id)}
            className="mb-2 block w-full rounded text-left hover:bg-surface-muted"
          >
            <span className="mb-1 flex flex-wrap justify-between gap-x-2 text-sm">
              <span className="font-medium">{names.get(d.id)}</span>
              <span className="tabular-nums">{usd(d.usd, locale)}</span>
            </span>
            <span className="block h-2 overflow-hidden rounded-full bg-surface-muted">
              <span
                className="block h-full rounded-full"
                style={{
                  width: (d.usd / ranked[0]!.usd) * 100 + '%',
                  background: d.blocked ? 'var(--error)' : 'var(--accent)',
                }}
              />
            </span>
          </button>
        ))}
        {report.unassigned.requests > 0 && (
          <p className="text-xs text-fg-muted">
            {fr ? 'Sans appareil' : 'Unassigned'} · {usd(report.unassigned.usd, locale)}
          </p>
        )}
      </Card>
    </div>
  );
}
