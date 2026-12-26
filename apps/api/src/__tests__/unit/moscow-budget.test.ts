import { afterEach, describe, expect, it } from 'vitest';
import { signTestToken } from '../harness';
import { routeHarness } from './route-fixtures';
import { reserveMoscow } from '../../lib/moscow-budget';
import { nextMonthStart } from '../../lib/ai-budget';
import { testerInstallationId } from '../../lib/installation';

const user = '11111111-1111-4111-8111-111111111111';
const off = { capUsd: null, alertUsd: null };
let h: ReturnType<typeof routeHarness>;
afterEach(() => h.restore());
async function setup(policy: Record<string, unknown> = {}, tester = false) {
  h = routeHarness();
  h.db.seed('audit_logs', [
    {
      id: crypto.randomUUID(),
      entity_table: 'ai_spending_policy',
      entity_id: 'monthly-usd',
      action: 'spending.policy_saved',
      after: {
        global: off,
        account: off,
        device: off,
        economyUsd: null,
        users: {},
        devices: {},
        ...policy,
      },
    },
  ]);
  const token = await signTestToken(user, { tester });
  const request = {
    token,
    installation: crypto.randomUUID(),
    preview: false,
    task: 'chat' as const,
    units: 1500,
  };
  return (options: Partial<Parameters<typeof reserveMoscow>[2]> = {}) =>
    reserveMoscow(h.ctx.shared, h.ctx.verifier, { ...request, ...options });
}
describe('Moscow reservations', () => {
  it('uses the verified tester device and records every billed attempt without content', async () => {
    const reserve = await setup({}, true);
    for (const task of ['chat', 'voice', 'speech'] as const)
      expect(await reserve({ task })).toEqual({ status: 204 });
    const rows = h.db.rows('ai_requests');
    expect(rows).toHaveLength(3);
    for (const row of rows) {
      expect(row.user_id).toBe(user);
      expect(row.estimated_cost_usd).toBeGreaterThan(0);
      expect(row.redacted_log).toEqual({
        installation: testerInstallationId(user),
        platform: 'flutter-web (tester)',
        purpose: 'moscow',
        stage: 'authorized_attempt',
      });
    }
  });
  it('prices and records a chat reply by who is asked for it: OpenRouter when the game names it, else Cloudflare', async () => {
    const reserve = await setup();
    expect(await reserve({ route: 'openrouter' })).toEqual({ status: 204 });
    expect(await reserve()).toEqual({ status: 204 });
    // A route this API does not know is priced as the task always was, never refused.
    expect(await reserve({ route: 'elsewhere' })).toEqual({ status: 204 });
    const [first, safetyNet, unknown] = h.db.rows('ai_requests');
    // 1500 characters: 750 input tokens, and the whole 210-token reply.
    expect(first).toMatchObject({
      task: 'character_dialogue',
      provider: 'openrouter',
      model: 'openai/gpt-6-luna',
    });
    expect(first!.estimated_cost_usd).toBeCloseTo((750 * 0.1 + 210 * 0.5) / 1e6, 9);
    for (const row of [safetyNet, unknown]) {
      expect(row).toMatchObject({
        task: 'character_dialogue',
        provider: 'cloudflare',
        model: '@cf/meta/llama-3.3-70b-instruct-fp8-fast',
      });
      expect(row!.estimated_cost_usd).toBeCloseTo((750 * 0.293 + 210 * 2.253) / 1e6, 9);
    }
    // A route means nothing for a learner's recorded take: one model hears it.
    expect(await reserve({ task: 'voice', route: 'openrouter' })).toEqual({ status: 204 });
    expect(h.db.rows('ai_requests').at(-1)).toMatchObject({
      task: 'speech_recognition',
      provider: 'cloudflare',
    });
  });
  it('prices and records a voice by the model asked for it: the lighter one for a live reply, else the model of the stored clips', async () => {
    const reserve = await setup();
    const line = { task: 'speech' as const, units: 57 };
    expect(await reserve({ ...line, route: 'live' })).toEqual({ status: 204 });
    expect(await reserve(line)).toEqual({ status: 204 });
    // A route this API does not know, and a chat's route, are priced as a voice always was, never refused.
    expect(await reserve({ ...line, route: 'elsewhere' })).toEqual({ status: 204 });
    expect(await reserve({ ...line, route: 'openrouter' })).toEqual({ status: 204 });
    const [live, stored, unknown, chatRoute] = h.db.rows('ai_requests');
    // 57 characters and the 120 of the delivery note; 4.83 s of sound at 25 audio tokens a second, rounded up.
    const sound = Math.ceil((57 / 13 + 0.45) * 25);
    expect(sound).toBe(121);
    expect(live).toMatchObject({
      task: 'speech_synthesis',
      provider: 'openrouter',
      model: 'google/gemini-3.8-flash-lite-tts',
    });
    expect(live!.estimated_cost_usd).toBeCloseTo(177 * 0.0000005 + sound * 0.000006, 9);
    for (const row of [stored, unknown, chatRoute]) {
      expect(row).toMatchObject({
        task: 'speech_synthesis',
        provider: 'openrouter',
        model: 'google/gemini-3.8-flash-tts',
      });
      expect(row!.estimated_cost_usd).toBeCloseTo(177 * 0.0000005 + sound * 0.000009, 9);
    }
    // The estimate of a live reply stays above the dearest clip the lighter model was billed for this length.
    expect(live!.estimated_cost_usd).toBeGreaterThan(0.000663);
    expect(live!.estimated_cost_usd).toBeLessThan(stored!.estimated_cost_usd as number);
  });
  it.each(['account', 'global', 'device', 'users', 'devices'])(
    'halts at the Studio %s request cap and returns the reset',
    async (scope) => {
      const rule = { ...off, maxRequests: 0 };
      const reserve = await setup(
        {
          [scope]:
            scope === 'users'
              ? { [user]: rule }
              : scope === 'devices'
                ? { [testerInstallationId(user)]: rule }
                : rule,
        },
        scope === 'devices',
      );
      expect(await reserve()).toEqual({
        status: 429,
        details: { reason: 'ai_monthly_rest', resumesAt: nextMonthStart(new Date()) },
      });
      expect(h.db.rows('ai_requests')).toHaveLength(0);
    },
  );
  it('refuses a projected overspend and fails closed if totals cannot be read', async () => {
    const reserve = await setup({ global: { capUsd: 1, alertUsd: null } });
    h.db.rpcs.ai_usage_totals = () => [
      {
        global_usd: 0.99999,
        account_usd: 0,
        device_usd: 0,
        global_requests: 1,
        account_requests: 0,
        device_requests: 0,
      },
    ];
    expect((await reserve()).status).toBe(429);
    h.db.rpcs.ai_usage_totals = () => [];
    expect((await reserve()).status).toBe(503);
    expect(h.db.rows('ai_requests')).toHaveLength(0);
  });
  it('rejects unsigned production traffic and never downgrades an invalid token to a guest', async () => {
    const reserve = await setup({ global: { ...off, capUsd: 0 } });
    expect((await reserve({ token: '' })).status).toBe(401);
    expect((await reserve({ token: 'bogus', preview: true })).status).toBe(401);
    expect((await reserve({ token: '', preview: true })).status).toBe(429);
  });
});

describe('Moscow usage meter', () => {
  it('reports the tightest percentage, without a dollar figure or paid request', async () => {
    const inspect = await setup({
      account: { ...off, capUsd: 10 },
      device: { ...off, maxRequests: 20 },
      global: { ...off, maxRequests: 100 },
    });
    h.db.rpcs.ai_usage_totals = () => [
      {
        global_usd: 0,
        global_requests: 48,
        account_usd: 6.25,
        account_requests: 18,
        device_usd: 0,
        device_requests: 15,
      },
    ];
    expect(await inspect({ task: 'usage' })).toEqual({
      status: 200,
      percent: 75,
      resumesAt: nextMonthStart(new Date()),
    });
    expect(h.db.rows('ai_requests')).toHaveLength(0);
  });
  it('distinguishes unlimited from zero allowance', async () => {
    const inspect = await setup();
    expect(await inspect({ task: 'usage' })).toMatchObject({ status: 200, percent: null });
    h.restore();
    const capped = await setup({ account: { ...off, maxRequests: 0 } });
    expect(await capped({ task: 'usage' })).toMatchObject({ status: 200, percent: 100 });
    expect(h.db.rows('ai_requests')).toHaveLength(0);
  });
});
