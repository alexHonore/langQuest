import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { spendStatus, type SpendPolicy } from '@langquest/contracts';
import { budgetedJobFetch, readSpend } from '@langquest/db/spending';
import { learnerAiBudget } from '../../lib/ai-budget';
import { signTestToken } from '../harness';
import { testerInstallationId, identifyInstallation } from '../../lib/installation';
import type { Logger } from '../../middleware/logging';
import { profileRow, routeHarness, type RouteHarness } from './route-fixtures';

const owner = 'a1234567-0000-4000-8000-000000000001';
const admin = 'a1234567-0000-4000-8000-000000000002';
const learner = 'a1234567-0000-4000-8000-000000000003';
const key = 'c'.repeat(32);
const path = '/v1/admin/spending';
const rule = (capUsd: number | null, alertUsd: number | null = null) => ({ capUsd, alertUsd });
const policy: SpendPolicy = {
  global: rule(25, 15),
  account: rule(10),
  economyUsd: 5,
  device: rule(7, 6),
  users: {},
  devices: {},
};
const spend = (
  amount: number | null,
  installation: string | null = key,
  user: string | null = learner,
) => ({
  id: crypto.randomUUID(),
  estimated_cost_usd: amount,
  user_id: user,
  created_at: new Date().toISOString(),
  redacted_log: installation
    ? { installation, platform: 'flutter-web', irrelevant: 'never return this' }
    : null,
});

describe('Studio spending controls', () => {
  let h: RouteHarness;
  let token: string;
  beforeEach(async () => {
    h = routeHarness({ roles: { [owner]: ['super_admin'], [admin]: ['admin'] } });
    token = await h.token(owner);
  });
  afterEach(() => h.restore());
  const save = (value: SpendPolicy, revision: string | null = null, actor = token) =>
    h.call(path, { method: 'PUT', token: actor, body: { revision, policy: value } });
  const budget = (device = key, staff = false) =>
    learnerAiBudget({
      service: h.ctx.shared.service,
      log: { info: vi.fn() } as unknown as Logger,
      staff,
      device,
      userId: learner,
      limits: { softUsd: 5, capUsd: 10 },
    });

  it('links verified tester spending to its device, counts old charges, and never leaks Auth fields', async () => {
    h.db.seed('auth_users', [
      { id: learner, app_metadata: { tester: true }, email: 'private@example.test' },
      { id: admin, user_metadata: { tester: true } },
    ]);
    h.db.seed('ai_requests', [{ ...spend(7, null), model: 'demo/call' }, spend(0.5, null, admin)]);
    const device = testerInstallationId(learner);
    const { json } = await h.call(path, { token });
    expect(json.data.devices).toMatchObject([
      {
        id: device,
        usd: 7,
        blocked: false,
        days: [{ usd: 7, requests: 1 }],
        models: [{ model: 'demo/call', usd: 7 }],
      },
    ]);
    expect(json.data.unassigned.usd).toEqual(0.5);
    expect(json.data.days).toMatchObject([{ usd: 7.5, requests: 2 }]);
    expect(JSON.stringify(json)).not.toContain('private@example');
    await save(policy);
    await expect(budget(device)).rejects.toMatchObject({ code: 'rate_limited' });
  });

  it('blocks only the intended tester through a new session, preserves limits and checks actor and revision', async () => {
    h.db.seed('auth_users', [{ id: learner, app_metadata: { tester: true } }]);
    h.db.seed('profiles', [profileRow(learner), profileRow(admin)]);
    const device = testerInstallationId(learner);
    const endpoint = '/v1/admin/devices/' + device + '/access';
    const change = (blocked: boolean, revision: string | null = null, actor = token) =>
      h.call(endpoint, { method: 'PUT', token: actor, body: { blocked, revision } });
    const learnerToken = await signTestToken(learner, { tester: true });
    const before = await save({ ...policy, devices: { [device]: rule(3) } });
    expect((await change(true, null, learnerToken)).status).toBe(403);
    expect((await change(true, null, await h.token(admin))).status).toBe(403);
    const stopped = await change(true);
    expect(stopped.status).toBe(200);
    const blocked = await h.call('/v1/me', {
      token: learnerToken,
      headers: { 'X-Installation-Id': crypto.randomUUID() },
    });
    expect(blocked.status).toBe(403);
    expect(blocked.json.error.details.reason).toBe('device_blocked');
    const report = await h.call(path, { token });
    expect(report.json.data.devices[0]).toMatchObject({
      id: device,
      blocked: true,
      accessRevision: stopped.json.data.revision,
    });
    expect((await h.call('/v1/me', { token: await h.token(admin) })).status).toBe(200);
    expect((await change(false)).status).toBe(409);
    expect((await change(false, stopped.json.data.revision)).status).toBe(200);
    expect((await h.call('/v1/me', { token: learnerToken })).status).toBe(200);
    const after = await h.call(path, { token });
    expect(after.json.data.revision).toBe(before.json.data.revision);
    expect(after.json.data.policy.devices[device].capUsd).toBe(3);
    expect(after.json.data.devices[0].blocked).toBe(false);
    expect(h.db.rows('audit_logs').filter((r) => r.entity_id === device)).toMatchObject([
      { action: 'device.blocked', actor_id: owner },
      { action: 'device.unblocked', actor_id: owner },
    ]);
  });

  it('authorizes before reading or mutating limits', async () => {
    expect((await h.call(path)).status).toBe(401);
    expect((await h.call(path, { token: await h.token(learner) })).status).toBe(403);
    const adminToken = await h.token(admin);
    expect((await h.call(path, { token: adminToken })).json.data.canEdit).toBe(false);
    expect((await save(policy, null, adminToken)).status).toBe(403);
    expect((await save({ ...policy, global: rule(10, 15) })).status).toBe(422);
    expect(h.db.rows('audit_logs')).toHaveLength(0);
  });

  it('persists versioned changes, audits the actor and refuses a stale save', async () => {
    const updated = await save(policy);
    expect(updated.status, JSON.stringify(updated.json)).toBe(200);
    expect((await save(policy)).status).toBe(409);
    const result = await h.call(path, { token });
    expect(result.json.data).toMatchObject({
      revision: updated.json.data.revision,
      policy,
      canEdit: true,
    });
    expect(h.db.rows('audit_logs')).toMatchObject([
      { action: 'spending.policy_saved', actor_id: owner },
    ]);
    expect((await save({ ...policy, global: rule(0) }, updated.json.data.revision)).status).toBe(
      200,
    );
  });

  it('groups by both account and device, including unassigned, unpriced and previous-month rows', async () => {
    h.db.seed('profiles', [profileRow(learner)]);
    h.db.seed('ai_requests', [
      spend(5),
      spend(2, 'd'.repeat(32)),
      spend(null),
      spend(3, null, null),
      { ...spend(25), created_at: '2020-01-01T00:00:00Z' },
    ]);
    const result = await h.call(path, { token });
    expect(result.status, JSON.stringify(result.json)).toBe(200);
    expect(result.json.data.totals).toEqual({ usd: 10, requests: 4, unpriced: 1 });
    expect(result.json.data.users[0]).toMatchObject({ id: learner, name: 'Test Learner', usd: 7 });
    expect(result.json.data.devices).toMatchObject([
      { id: key, accounts: [{ id: learner, usd: 5, unpriced: 1, requests: 2 }], usd: 5 },
      { usd: 2 },
    ]);
    expect(result.json.data.unassigned.usd).toBe(3);
    expect(JSON.stringify(result.json)).not.toContain('never return this');
  });

  it('checks the exact device ceiling and per-user override without bypassing the global cap', async () => {
    await save({ ...policy, devices: { [key]: rule(3) }, users: { [learner]: rule(4) } });
    h.db.seed('ai_requests', [spend(4)]);
    await expect(budget()).rejects.toMatchObject({ code: 'rate_limited' });
    expect((await budget('d'.repeat(32))).mode).toBe('resting');
    h.db.seed('ai_requests', [spend(21, null, null)]);
    await expect(budget('d'.repeat(32), true)).rejects.toMatchObject({ code: 'rate_limited' });
    const send = vi.fn();
    expect(
      (
        await budgetedJobFetch(h.ctx.shared.service, send)('https://example.test', {
          method: 'POST',
        })
      ).status,
    ).toBe(402);
    expect(send).not.toHaveBeenCalled();
  });

  it('uses service-side totals and does not ignore database failures or an incomplete result', async () => {
    await save(policy);
    h.db.rpcs.ai_usage_totals = (args) => {
      expect(args).toMatchObject({ p_user_id: learner, p_global: true, p_installation: key });
      return [
        {
          global_usd: 18,
          account_usd: 6,
          device_usd: 2,
          global_requests: 3,
          account_requests: 2,
          device_requests: 1,
        },
      ];
    };
    expect((await budget()).mode).toBe('economy');
    h.db.rpcs.ai_usage_totals = () => [];
    await expect(budget()).rejects.toThrow('Invalid spending totals');
    h.db.fail('rpc:ai_usage_totals', {
      status: 503,
      code: 'P0001',
      message: 'ledger unavailable',
    });
    await expect(budget()).rejects.toThrow('ledger unavailable');
    expect(h.db.requests.some((r) => r.target === 'ai_requests')).toBe(false);
  });

  it('applies device-only caps to a shared installation even if the active user has never spent', async () => {
    await save({ ...policy, global: rule(null), account: rule(null), economyUsd: null });
    h.db.seed('ai_requests', [spend(7, key, admin)]);
    await expect(budget()).rejects.toMatchObject({ code: 'rate_limited' });
    expect((await budget('e'.repeat(32))).mode).toBe('normal');
  });

  it('counts unpriced attempts and checks request ceilings independently of price', async () => {
    const base = {
      ...policy,
      global: rule(null),
      account: rule(null),
      device: rule(null),
      economyUsd: null,
    };
    const one = { ...rule(null), maxRequests: 1 };
    const created = await save({ ...base, device: one });
    h.db.seed('ai_requests', [spend(null)]);
    await expect(budget()).rejects.toMatchObject({ code: 'rate_limited' });
    expect((await budget('a'.repeat(32))).mode).toBe('normal');
    const account = await save({ ...base, account: one }, created.json.data.revision);
    await expect(budget('a'.repeat(32))).rejects.toMatchObject({ code: 'rate_limited' });
    await save({ ...base, global: one }, account.json.data.revision);
    await expect(budget('a'.repeat(32), true)).rejects.toMatchObject({ code: 'rate_limited' });
    const send = vi.fn();
    expect(
      (
        await budgetedJobFetch(h.ctx.shared.service, send)('https://example.test', {
          method: 'POST',
        })
      ).status,
    ).toBe(402);
    expect(send).not.toHaveBeenCalled();
    expect(spendStatus(0, one, 1)).toBe('paused');
    expect((await save({ ...base, device: { ...one, maxRequests: 1.5 } })).status).toBe(422);
  });

  it('handles zero caps, decimal boundaries, pagination and rollover', async () => {
    expect(spendStatus(0, rule(0))).toBe('paused');
    expect(spendStatus(6, policy.device)).toBe('alert');
    expect(spendStatus(7, policy.device)).toBe('paused');
    h.db.seed(
      'ai_requests',
      Array.from({ length: 1002 }, () => spend(0.01)),
    );
    expect((await readSpend(h.ctx.shared.service, new Date())).totals.usd).toBe(10.02);
    expect((await readSpend(h.ctx.shared.service, new Date('2023-02-01'))).totals.usd).toBe(0);
  });

  it('uses a pseudonymous installation and an account fallback for malformed client tags', () => {
    const p = {
      userId: learner,
      accessToken: 'redacted',
      roles: [],
      expiresAt: 123,
      email: null,
      tokenRole: 'authenticated',
    };
    const result = identifyInstallation(p, owner, 'flutter-web')!;
    expect(result.installation).toMatch(/^[a-f0-9]{32}$/);
    expect(identifyInstallation(p, owner, 'flutter-web')).toEqual(result);
    expect(identifyInstallation(p, 'other', 'forged')).toEqual(
      identifyInstallation(p, undefined, undefined),
    );
    expect(identifyInstallation(null, owner, 'flutter-web')).toBeUndefined();
  });
});
