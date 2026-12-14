import {
  DeviceIdSchema,
  DeviceAccessSavedSchema,
  DeviceAccessUpdateSchema,
  SpendingReportSchema,
  SpendingSavedSchema,
  SpendingUpdateSchema,
  type SpendingUpdate,
} from '@langquest/contracts';
import { DbError } from '@langquest/db/errors';
import { z } from 'zod';
import {
  emptyDevice,
  emptyMeter,
  policyStream,
  readSpend,
  readSpendPolicy,
} from '@langquest/db/spending';
import { sha256Hex } from '@langquest/telemetry/privacy';
import type { DefineRoute } from '../../app';
import { problem, respondOk } from '../../http/envelope';
import {
  allowed,
  accessRevision,
  deviceAccess,
  deviceAccessList,
  DEVICE_ACCESS,
  testerRoster,
} from '../../lib/device-access';
import { parseBody, parseParams } from '../../http/validate';
import { aiBudgetLimits, monthOf } from '../../lib/ai-budget';
import type { RequestServices } from '../../services/context';

async function current(s: RequestServices): Promise<SpendingUpdate> {
  const saved = await readSpendPolicy(s.service);
  if (saved) return saved;
  const limits = aiBudgetLimits(s.config.env);
  return {
    revision: null,
    policy: {
      global: { capUsd: null, alertUsd: null },
      account: { capUsd: limits.capUsd, alertUsd: null },
      economyUsd: limits.softUsd,
      device: { capUsd: null, alertUsd: null },
      users: {},
      devices: {},
    },
  };
}

function nextRevision(previous: string | null) {
  const bytes = sha256Hex('langquest/spending/' + (previous ?? 'initial'));
  return [
    bytes.slice(0, 8),
    bytes.slice(8, 12),
    '8' + bytes.slice(13, 16),
    '8' + bytes.slice(17, 20),
    bytes.slice(20, 32),
  ].join('-');
}

const daysOf = (meters: Map<string, ReturnType<typeof emptyMeter>>) =>
  [...meters]
    .map(([date, meter]) => ({ date, ...meter }))
    .sort((a, b) => a.date.localeCompare(b.date));

export function registerSpendRoutes(define: DefineRoute) {
  define('adminDeviceAccess', { role: 'admin' }, async (c) => {
    const s = c.get('services')!;
    const { principal } = s.requireUser();
    if (!principal.roles.includes('super_admin'))
      throw problem.forbidden('Only a super admin may block or unblock a device');
    const { deviceId } = parseParams(c, z.object({ deviceId: DeviceIdSchema }));
    const body = await parseBody(c, DeviceAccessUpdateSchema);
    const currentState = await deviceAccess(s.service, deviceId);
    const conflict = () => problem.conflict('Device access changed. Refresh before trying again.');
    if (body.revision !== currentState.accessRevision || body.blocked === currentState.blocked)
      throw conflict();
    const revision = accessRevision(deviceId, body.revision);
    const { error } = await s.service.from('audit_logs').insert({
      id: revision,
      entity_table: DEVICE_ACCESS,
      entity_id: deviceId,
      actor_id: principal.userId,
      actor_role: 'super_admin',
      request_id: s.requestId,
      action: body.blocked ? 'device.blocked' : 'device.unblocked',
      before: { blocked: currentState.blocked, revision: body.revision },
      after: { blocked: body.blocked },
    });
    if (error?.code === '23505') throw conflict();
    if (error) throw new DbError(error, 'device.changeAccess');
    return respondOk(c, DeviceAccessSavedSchema.parse({ blocked: body.blocked, revision }));
  });
  define('adminSpending', { role: 'admin' }, async (c) => {
    const s = c.get('services')!;
    const { principal } = s.requireUser();
    const now = new Date();
    const [{ policy, revision }, access, testers] = await Promise.all([
      current(s),
      deviceAccessList(s.service),
      testerRoster(s.service),
    ]);
    const summary = await readSpend(s.service, now, undefined, testers);
    for (const [userId, id] of testers) {
      if (!summary.users.has(userId)) summary.users.set(userId, emptyMeter());
      if (!summary.devices.has(id)) summary.devices.set(id, emptyDevice('tester'));
      const device = summary.devices.get(id)!;
      if (!device.users.has(userId)) device.users.set(userId, emptyMeter());
    }
    for (const id of access.keys())
      if (!summary.devices.has(id)) summary.devices.set(id, emptyDevice('unknown'));
    // Keep configured subjects visible across the monthly rollover.
    for (const id of Object.keys(policy.users))
      if (!summary.users.has(id)) summary.users.set(id, emptyMeter());
    for (const id of Object.keys(policy.devices))
      if (!summary.devices.has(id)) summary.devices.set(id, emptyDevice('unknown'));
    const nameById = new Map<string, string>();
    const staff = new Set<string>();
    const ids = [...summary.users.keys()];
    for (let i = 0; i < ids.length; i += 80) {
      const chunk = ids.slice(i, i + 80);
      const [people, roles] = await Promise.all([
        s.service
          .from('profiles')
          .select('user_id,display_name')
          .in('user_id', chunk)
          .is('deleted_at', null),
        s.service.from('user_roles').select('user_id,expires_at').in('user_id', chunk),
      ]);
      if (people.error || roles.error) throw problem.provider('Account information is unavailable');
      for (const p of people.data) if (p.display_name) nameById.set(p.user_id, p.display_name);
      for (const r of roles.data)
        if (!r.expires_at || Date.parse(r.expires_at) > now.getTime()) staff.add(r.user_id);
    }
    const users = ids
      .map((id) => ({
        id,
        name: nameById.get(id) ?? null,
        staff: staff.has(id),
        ...summary.users.get(id)!,
      }))
      .sort((a, b) => b.usd - a.usd);
    const devices = [...summary.devices]
      .map(([id, { users, days, models, ...meter }]) => ({
        id,
        ...(access.get(id) ?? allowed),
        days: daysOf(days),
        models: [...models]
          .map(([model, usage]) => ({ model, ...usage }))
          .sort((a, b) => b.usd - a.usd),
        ...meter,
        accounts: [...users].map(([id, usage]) => ({ id, ...usage })).sort((a, b) => b.usd - a.usd),
      }))
      .sort((a, b) => b.usd - a.usd);
    c.header('Cache-Control', 'private, no-store');
    return respondOk(
      c,
      SpendingReportSchema.parse({
        month: monthOf(now),
        revision,
        policy,
        canEdit: principal.roles.includes('super_admin'),
        days: daysOf(summary.days),
        totals: summary.totals,
        unassigned: summary.unassigned,
        users,
        devices,
      }),
    );
  });

  define('adminSpendingPut', { role: 'admin' }, async (c) => {
    const s = c.get('services')!;
    const { principal } = s.requireUser();
    if (!principal.roles.includes('super_admin'))
      throw problem.forbidden('Only a super admin may change spending limits');
    const body = await parseBody(c, SpendingUpdateSchema);
    const previous = await current(s);
    const conflict = () =>
      problem.conflict('Limits changed in another session. Refresh before saving.');
    if (previous.revision !== body.revision) throw conflict();
    const revision = nextRevision(previous.revision);
    // The audit entry is the versioned policy itself. A write cannot succeed
    // without recording its actor, and the unique key guards concurrent saves.
    const { error } = await s.service.from('audit_logs').insert({
      id: revision,
      ...policyStream,
      actor_id: principal.userId,
      actor_role: 'super_admin',
      request_id: s.requestId,
      before: { revision: previous.revision },
      after: body.policy,
    });
    if (error?.code === '23505') throw conflict();
    if (error) throw new DbError(error, 'spending.save');
    return respondOk(c, SpendingSavedSchema.parse({ revision }));
  });
}
