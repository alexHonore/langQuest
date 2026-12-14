import {
  hasUsageLimit,
  spendStatus,
  SpendPolicySchema,
  type SpendingUpdate,
} from '@langquest/contracts';
import type { DbClient } from './client';
import { DbError } from './errors';

// Each change is one immutable event. The indexed (entity_table, entity_id,
// created_at) stream is admin-readable and only the service role can append.
// A deterministic successor id makes competing saves of a revision conflict.
export const policyStream = {
  entity_table: 'ai_spending_policy',
  entity_id: 'monthly-usd',
  action: 'spending.policy_saved',
};

export async function readSpendPolicy(db: DbClient): Promise<SpendingUpdate | null> {
  const { data, error } = await db
    .from('audit_logs')
    .select('id,after')
    .match(policyStream)
    .order('created_at', { ascending: false })
    .limit(1)
    .maybeSingle();
  if (error) throw new DbError(error, 'spending.read');
  return data ? { revision: data.id, policy: SpendPolicySchema.parse(data.after) } : null;
}

export interface Meter {
  usd: number;
  requests: number;
  unpriced: number;
}
export const emptyMeter = (): Meter => ({ usd: 0, requests: 0, unpriced: 0 });
function add(meter: Meter, usd: number | null) {
  meter.requests++;
  if (usd === null) meter.unpriced++;
  else meter.usd = Math.round((meter.usd + Number(usd)) * 1e9) / 1e9;
}

function addGroup(map: Map<string, Meter>, key: string, usd: number | null) {
  const meter = map.get(key) ?? emptyMeter();
  add(meter, usd);
  map.set(key, meter);
}
export type DeviceMeter = Meter & {
  platform: string;
  users: Map<string, Meter>;
  days: Map<string, Meter>;
  models: Map<string, Meter>;
  lastRequestAt: string | null;
};
export const emptyDevice = (platform: string): DeviceMeter => ({
  ...emptyMeter(),
  platform,
  users: new Map(),
  days: new Map(),
  models: new Map(),
  lastRequestAt: null,
});
export type SpendSummary = {
  days: Map<string, Meter>;
  totals: Meter;
  unassigned: Meter;
  users: Map<string, Meter>;
  devices: Map<string, DeviceMeter>;
};

// Read existing ledger entries, including jobs, staff probes and failed attempts.
// Never treat a partial page set as the total. Fetch only the two tags needed
// for device attribution, never the raw log, prompt or recording.
export async function readSpend(
  db: DbClient,
  now: Date,
  scope?: BudgetScope,
  testers?: ReadonlyMap<string, string>,
): Promise<SpendSummary> {
  const summary: SpendSummary = {
    days: new Map(),
    totals: emptyMeter(),
    unassigned: emptyMeter(),
    users: new Map(),
    devices: new Map(),
  };
  const start = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1);
  const end = Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + 1, 1);
  let from = 0;
  for (;;) {
    let q = db
      .from('ai_requests')
      .select(
        'user_id,created_at,model,estimated_cost_usd,installation:redacted_log->>installation,platform:redacted_log->>platform',
        { count: 'exact' },
      )
      .gte('created_at', new Date(start).toISOString())
      .lt('created_at', new Date(end).toISOString());
    if (scope && !scope.global) {
      if (scope.device && scope.userId)
        q = q.or('user_id.eq.' + scope.userId + ',redacted_log->>installation.eq.' + scope.device);
      else if (scope.device) q = q.eq('redacted_log->>installation', scope.device);
      else if (scope.userId) q = q.eq('user_id', scope.userId);
    }
    const { data, error, count } = await q
      .order('created_at')
      .order('id')
      .range(from, from + 999);
    if (error) throw new DbError(error, 'spending.ledger');
    for (const row of data) {
      const price = row.estimated_cost_usd;
      add(summary.totals, price);
      const date = new Date(row.created_at).toISOString().slice(0, 10);
      if (!scope) addGroup(summary.days, date, price);
      if (row.user_id) {
        const user = summary.users.get(row.user_id) ?? emptyMeter();
        add(user, price);
        summary.users.set(row.user_id, user);
      }
      // Tester accounts are one per unlock. A trusted Auth roster can link
      // their old untagged calls without guessing a device for other users.
      const tester = row.user_id ? testers?.get(row.user_id) : undefined;
      const key = tester ?? row.installation;
      if (!key || !/^[a-f0-9]{32}$/.test(key) || !row.user_id) {
        add(summary.unassigned, price);
        continue;
      }
      const device =
        summary.devices.get(key) ?? emptyDevice(tester ? 'tester' : row.platform || 'unknown');
      if (!scope) {
        if (row.platform) device.platform = row.platform;
        device.lastRequestAt = row.created_at;
        addGroup(device.days, date, price);
        addGroup(device.models, row.model || 'unknown', price);
      }
      add(device, price);
      const usage = device.users.get(row.user_id) ?? emptyMeter();
      add(usage, price);
      device.users.set(row.user_id, usage);
      summary.devices.set(key, device);
    }
    from += data.length;
    if (count === null) throw new Error('Missing spending ledger count');
    if (from >= count) return summary;
    if (!data.length) throw new Error('Incomplete spending ledger');
  }
}

type BudgetScope = { userId: string | null; device: string | null; global: boolean };

// Never cache enforcement decisions. During a rolling migration, only a missing
// RPC (PostgREST PGRST202) may fall back to the same fully paginated ledger.
export async function readBudgetTotals(db: DbClient, now: Date, scope: BudgetScope) {
  const { data, error } = await db.rpc('ai_usage_totals', {
    p_start: new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 1)).toISOString(),
    p_end: new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + 1, 1)).toISOString(),
    p_global: scope.global,
    ...(scope.userId ? { p_user_id: scope.userId } : {}),
    ...(scope.device ? { p_installation: scope.device } : {}),
  });
  if (error?.code === 'PGRST202') {
    const ledger = await readSpend(db, now, scope);
    return {
      global_requests: scope.global ? ledger.totals.requests : 0,
      account_requests: scope.userId ? (ledger.users.get(scope.userId)?.requests ?? 0) : 0,
      device_requests: scope.device ? (ledger.devices.get(scope.device)?.requests ?? 0) : 0,
      global_usd: scope.global ? ledger.totals.usd : 0,
      account_usd: scope.userId ? (ledger.users.get(scope.userId)?.usd ?? 0) : 0,
      device_usd: scope.device ? (ledger.devices.get(scope.device)?.usd ?? 0) : 0,
    };
  }
  if (error) throw new DbError(error, 'spending.totals');
  const totals = data[0];
  if (
    !totals ||
    ![totals.global_requests, totals.account_requests, totals.device_requests].every(
      (v) => Number.isSafeInteger(v) && v >= 0,
    ) ||
    ![totals.global_usd, totals.account_usd, totals.device_usd].every(
      (v) => Number.isFinite(v) && v >= 0,
    )
  ) {
    throw new Error('Invalid spending totals');
  }
  return totals;
}

// Jobs run outside the API Worker. Check each paid submission, including
// a retry or fallback. Read-only model discovery remains available.
export function budgetedJobFetch(db: DbClient, base: typeof fetch): typeof fetch {
  return async (input, init) => {
    if (
      (init?.method ?? (input instanceof Request ? input.method : 'GET')).toUpperCase() === 'POST'
    ) {
      const rule = (await readSpendPolicy(db))?.policy.global;
      if (hasUsageLimit(rule)) {
        const totals = await readBudgetTotals(db, new Date(), {
          global: true,
          userId: null,
          device: null,
        });
        if (spendStatus(totals.global_usd, rule, totals.global_requests) === 'paused') {
          return Response.json(
            { error: { message: 'AI spending paused until next month', code: 402 } },
            { status: 402 },
          );
        }
      }
    }
    return base(input, init);
  };
}
