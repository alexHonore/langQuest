/**
 * The per-learner monthly AI budget (`lib/ai-budget.ts`, migration 172; owner's rule of 2026-12-11: about $10 of AI
 * calls a month per learner at most). Through the real app and the offline fakes: the learner's spend this month is the
 * `ai_requests` ledger; from the soft limit the economy route answers (dialect calls and evaluations take the global,
 * cheaper models); from the cap, new calls and pronunciation reports rest until the 1st of next month with a neutral
 * `rate_limited` (no amount, no meter) and no model call. Staff are not limited; an unreadable spend fails open.
 */
import { ModelProfileRegistry } from '@langquest/ai';
import { bytesToBase64, pcm16ToWav } from '@langquest/ai/util';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { AI_LEARNER_CAP_USD_DEFAULT, AI_LEARNER_SOFT_USD_DEFAULT, aiBudgetLimits, budgetModeFor, economise, nextMonthStart, resetAiBudgetCache } from '../../lib/ai-budget';
import { buildAiServices } from '../../services/ai';
import { enrollmentRow, profileRow, routeHarness, type DbRow } from './route-fixtures';

const LEARNER = '11111111-1111-4111-8111-111111111111';
const NOW = () => new Date().toISOString();

const tone = (ms: number, hz: number, rate = 16_000): Uint8Array => {
  const n = Math.round((ms / 1000) * rate);
  const out = new Uint8Array(n * 2);
  const view = new DataView(out.buffer);
  for (let i = 0; i < n; i += 1) view.setInt16(i * 2, Math.round(Math.sin((2 * Math.PI * hz * i) / rate) * 0.3 * 32767), true);
  return out;
};
const expression = (variety: string, text: string): DbRow => ({ id: crypto.randomUUID(), target_variety_id: variety, canonical_text: text, state: 'published', intent_id: 'greet', origin: 'authored', register: 'neutral', difficulty: 1, reviewed: true, reviewer_id: null, scenario_tags: [], phonetic_annotations: {}, script_annotations: {}, content_rights_id: null, created_at: NOW(), updated_at: NOW() });
/** A ledger row of this month (or of [at]) for the learner. */
const spent = (usd: number, at = NOW()): DbRow => ({ id: crypto.randomUUID(), user_id: LEARNER, enrollment_id: null, task: 'character_dialogue', provider: 'openrouter', model: 'anthropic/claude-sonnet-5.5', profile_id: null, fallback_index: 0, latency_ms: 900, input_tokens: 1000, output_tokens: 200, audio_seconds: null, estimated_cost_usd: usd, success: true, error_code: null, trace_id: null, redacted_log: null, created_at: at });

const REPORT = JSON.stringify({ lines: [{ line: 1, targetIpa: 't', heardIpa: 'h', heard: 'x', matchesTarget: true, score: 80, words: [], tip: '' }], summary: 'Clair.', strengths: [], focus: [] });

async function setup(options: { roles?: Record<string, string[]> } = {}) {
  const h = routeHarness({ openRouter: true, roles: options.roles as never });
  h.db.seed('profiles', [profileRow(LEARNER)]);
  const [russian] = h.db.seed('user_course_enrollments', [enrollmentRow(LEARNER, 'russian', { source_language_code: 'fr' })]);
  const [hello] = h.db.seed('expressions', [expression('ru', 'Здравствуйте!')]);
  h.openrouter.chat = () => REPORT;
  return { h, token: await h.token(LEARNER), enrollmentId: russian!.id as string, helloId: hello!.id as string };
}
type Fixture = Awaited<ReturnType<typeof setup>>;

const report = (f: Fixture, headers: Record<string, string> = {}) =>
  f.h.call('/v1/speech/pronunciation-report', {
    token: f.token,
    headers,
    body: {
      enrollmentId: f.enrollmentId,
      targetVarietyId: 'ru',
      takes: [{ expressionId: f.helloId, audio: { source: 'inline', base64: bytesToBase64(pcm16ToWav(tone(700, 220), 16_000)), encoding: 'wav', sampleRateHz: 16_000 }, recording: { peakLevelDb: -14 } }],
      clientRequestId: crypto.randomUUID(),
    },
  });

describe('the monthly budget', () => {
  it('normal below the soft limit, the economy route from it, resting from the cap (both can be set; soft never above cap)', () => {
    const limits = aiBudgetLimits({});
    expect(limits).toEqual({ softUsd: AI_LEARNER_SOFT_USD_DEFAULT, capUsd: AI_LEARNER_CAP_USD_DEFAULT });
    expect([0, 4.99, 5, 9.99, 10, 25].map((usd) => budgetModeFor(usd, limits))).toEqual(['normal', 'normal', 'economy', 'economy', 'resting', 'resting']);
    expect(aiBudgetLimits({ AI_LEARNER_SOFT_USD: 3, AI_LEARNER_CAP_USD: 6 })).toEqual({ softUsd: 3, capUsd: 6 });
    expect(aiBudgetLimits({ AI_LEARNER_SOFT_USD: 8, AI_LEARNER_CAP_USD: 4 })).toEqual({ softUsd: 4, capUsd: 4 });
  });

  it('a resting learner\'s AI comes back on the 1st of next month (UTC)', () => {
    expect(nextMonthStart(new Date('2026-12-31T23:59:59Z'))).toBe('2027-01-01T00:00:00.000Z');
    expect(nextMonthStart(new Date('2026-02-10T08:00:00Z'))).toBe('2026-03-01T00:00:00.000Z');
  });

  it('the economy route: dialect calls and evaluations take the global models; other courses keep theirs', () => {
    const registry = new ModelProfileRegistry();
    const model = (task: 'character_dialogue' | 'learner_evaluation', targetVariety: string) => registry.resolve({ task, targetVariety: targetVariety as never, sourceLanguage: 'fr' }).primaryModel;
    const before = { aryCall: model('character_dialogue', 'ary'), lnEval: model('learner_evaluation', 'ln'), ruCall: model('character_dialogue', 'ru') };
    expect(before.aryCall).toBe('anthropic/claude-sonnet-5.5');
    economise(registry);
    expect(model('character_dialogue', 'ary')).toBe(before.ruCall);
    expect(model('character_dialogue', 'rw')).toBe(before.ruCall);
    expect(model('learner_evaluation', 'ln')).not.toBe(before.lnEval);
    expect(model('learner_evaluation', 'ln')).toBe(model('learner_evaluation', 'ru'));
    expect(model('character_dialogue', 'ru')).toBe(before.ruCall);
  });
});

describe('through the app', () => {
  let f: Fixture;
  beforeEach(() => resetAiBudgetCache());
  afterEach(() => f.h.restore());

  it('past the cap, a pronunciation report rests until next month: no model call, no amount', async () => {
    f = await setup();
    f.h.db.seed('ai_requests', [spent(6), spent(4.5), spent(30, '2026-01-15T10:00:00Z')]);
    const res = await report(f);
    expect(res.status, JSON.stringify(res.json)).toBe(429);
    expect(res.json.error.code).toBe('rate_limited');
    expect(res.json.error.details).toEqual({ reason: 'ai_monthly_rest', resumesAt: nextMonthStart(new Date()) });
    expect(JSON.stringify(res.json)).not.toMatch(/\$|usd|10\.5/i);
    expect(f.h.openrouter.calls).toHaveLength(0);
  });

  it('past the cap, a new call rests too', async () => {
    f = await setup();
    f.h.db.seed('ai_requests', [spent(12)]);
    const res = await f.h.call('/v1/ai/conversation/session', { token: f.token, body: { enrollmentId: f.enrollmentId, clientSessionId: crypto.randomUUID(), mode: 'text_only' } });
    expect(res.status, JSON.stringify(res.json)).toBe(429);
    expect(res.json.error.details.reason).toBe('ai_monthly_rest');
    expect(f.h.db.writes('conversation_sessions')).toHaveLength(0);
  });

  it('attributes real adapter rows to a pseudonymous installation and applies a zero device limit before a second report', async () => {
    f = await setup();
    const id = crypto.randomUUID();
    const headers = { 'X-Installation-Id': id, 'X-Client-Platform': 'flutter-web' };
    expect((await report(f, headers)).status).toBe(200);
    await f.h.flush();
    const ledger = f.h.db.rows('ai_requests');
    expect(ledger.length).toBeGreaterThan(0);
    expect(JSON.stringify(ledger)).not.toContain(id);
    const tags = ledger[0]!.redacted_log as { installation: string; platform: string };
    expect(tags.installation).toMatch(/^[a-f0-9]{32}$/);
    expect(tags.platform).toBe('flutter-web');
    const off = { capUsd: null, alertUsd: null };
    f.h.db.seed('audit_logs', [{
      id: crypto.randomUUID(), entity_table: 'ai_spending_policy', entity_id: 'monthly-usd', action: 'spending.policy_saved',
      after: { global: off, account: off, device: off, economyUsd: null, users: {}, devices: { [tags.installation]: { capUsd: 0, alertUsd: null } } },
    }]);
    const calls = f.h.openrouter.calls.length;
    expect((await report(f, headers)).status).toBe(429);
    expect(f.h.openrouter.calls).toHaveLength(calls);
    expect((await report(f, { ...headers, 'X-Installation-Id': crypto.randomUUID() })).status).toBe(200);
  });

  it('past the soft limit, the report still answers, on the economy route; below it, the configured route', async () => {
    f = await setup();
    const economy: (boolean | undefined)[] = [];
    f.h.ctx.shared.aiFactory = async (deps) => {
      economy.push(deps.economy);
      return buildAiServices(deps);
    };
    expect((await report(f)).status).toBe(200);
    f.h.db.seed('ai_requests', [spent(5.5)]);
    resetAiBudgetCache();
    expect((await report(f)).status).toBe(200);
    expect(economy).toEqual([false, true]);
  });

  it('staff are not limited; a spend that cannot be read fails open', async () => {
    f = await setup({ roles: { [LEARNER]: ['admin'] } });
    f.h.db.seed('ai_requests', [spent(50)]);
    expect((await report(f)).status).toBe(200);
    f.h.restore();

    f = await setup();
    f.h.db.seed('ai_requests', [spent(50)]);
    f.h.db.fail('rpc:ai_spend_this_month', { status: 404, code: 'PGRST202', message: 'Could not find the function (migration 172 not applied yet)' });
    expect((await report(f)).status).toBe(200);
  });
});
