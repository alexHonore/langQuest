/**
 * `POST /v1/tester/unlock`: the shared passcode opens the app for testers. A right one makes a tester account and
 * answers its session; three wrong ones from one client lock it for eight hours from the third; a right one clears
 * the count; an unset passcode keeps the door shut; clients are counted apart.
 */
import { describe, expect, it } from 'vitest';
import { createApp } from '../../app';
import { call, offlineEnv } from '../harness';
import { samePasscode, TESTER_LOCKOUT_MS, type TesterAccess } from '../../routes/learner/tester';

const PASSCODE = 'test-passcode-42';
const HOUR = 60 * 60 * 1000;

function fakeAccess() {
  const failures: { key: string; at: Date }[] = [];
  const created: (string | undefined)[] = [];
  const access: TesterAccess = {
    async failuresSince(key, since) {
      return failures
        .filter((f) => f.key === key && f.at > since)
        .map((f) => f.at)
        .sort((a, b) => b.getTime() - a.getTime());
    },
    async recordFailure(key, at) {
      failures.push({ key, at });
    },
    async clearFailures(key, before) {
      for (let i = failures.length - 1; i >= 0; i--)
        if (failures[i]!.key === key || failures[i]!.at < before) failures.splice(i, 1);
    },
    async createTester(uiLocale) {
      created.push(uiLocale);
      return {
        accessToken: `access-${created.length}`,
        refreshToken: `refresh-${created.length}`,
        expiresAt: new Date(Date.now() + HOUR).toISOString(),
      };
    },
  };
  return { access, failures, created };
}

function harness(passcode: string | undefined = PASSCODE) {
  const fake = fakeAccess();
  let now = new Date('2026-12-11T12:00:00Z');
  const app = createApp({
    env: { ...offlineEnv, TESTER_PASSCODE: passcode },
    logSink: () => {},
    testerAccess: fake.access,
    now: () => now,
  });
  const tryCode = (code: string, ip = '203.0.113.7') =>
    call(app, '/v1/tester/unlock', {
      body: { passcode: code, uiLocale: 'fr' },
      headers: { 'cf-connecting-ip': ip },
    });
  return {
    ...fake,
    tryCode,
    advance: (ms: number) => (now = new Date(now.getTime() + ms)),
    now: () => now,
  };
}

describe('POST /v1/tester/unlock', () => {
  it('opens with the right passcode: a tester account and its session', async () => {
    const h = harness();
    const res = await h.tryCode(PASSCODE);
    expect(res.status).toBe(200);
    expect(res.json).toMatchObject({
      ok: true,
      data: { status: 'unlocked', accessToken: 'access-1', refreshToken: 'refresh-1' },
    });
    expect(h.created).toEqual(['fr']);
  });

  it('ignores spaces around the passcode, but not its case', async () => {
    const h = harness();
    expect((await h.tryCode(`  ${PASSCODE} `)).json.data.status).toBe('unlocked');
    expect((await h.tryCode(PASSCODE.toUpperCase())).json.data.status).toBe('wrong');
  });

  it('says how many tries are left, then locks for eight hours after the third wrong one', async () => {
    const h = harness();
    expect((await h.tryCode('nope')).json.data).toEqual({ status: 'wrong', attemptsLeft: 2 });
    h.advance(HOUR);
    expect((await h.tryCode('nope')).json.data).toEqual({ status: 'wrong', attemptsLeft: 1 });
    h.advance(HOUR);
    const third = h.now();
    expect((await h.tryCode('nope')).json.data).toEqual({
      status: 'locked',
      retryAt: new Date(third.getTime() + TESTER_LOCKOUT_MS).toISOString(),
    });
    // Even the right passcode waits out the lock, and the waiting try is not counted.
    h.advance(HOUR);
    expect((await h.tryCode(PASSCODE)).json.data).toEqual({
      status: 'locked',
      retryAt: new Date(third.getTime() + TESTER_LOCKOUT_MS).toISOString(),
    });
    expect(h.created).toEqual([]);
    expect(h.failures).toHaveLength(3);
    // Eight hours after the third, it opens again.
    h.advance(7 * HOUR + 1000);
    expect((await h.tryCode(PASSCODE)).json.data.status).toBe('unlocked');
  });

  it('a right passcode clears the count', async () => {
    const h = harness();
    await h.tryCode('nope');
    await h.tryCode('nope');
    expect((await h.tryCode(PASSCODE)).json.data.status).toBe('unlocked');
    expect((await h.tryCode('nope')).json.data).toEqual({ status: 'wrong', attemptsLeft: 2 });
  });

  it('counts each client apart', async () => {
    const h = harness();
    for (let i = 0; i < 3; i++) await h.tryCode('nope', '198.51.100.1');
    expect((await h.tryCode(PASSCODE, '198.51.100.1')).json.data.status).toBe('locked');
    expect((await h.tryCode(PASSCODE, '198.51.100.2')).json.data.status).toBe('unlocked');
  });

  it('stays shut when no passcode is configured', async () => {
    const h = harness('');
    const res = await h.tryCode(PASSCODE);
    expect(res.json).toMatchObject({ ok: false, error: { code: 'capability_unsupported' } });
    expect(h.created).toEqual([]);
  });

  it('refuses a body without a passcode', async () => {
    const h = harness();
    const res = await call(
      createApp({
        env: { ...offlineEnv, TESTER_PASSCODE: PASSCODE },
        logSink: () => {},
        testerAccess: h.access,
      }),
      '/v1/tester/unlock',
      { body: {} },
    );
    expect(res.json).toMatchObject({ ok: false, error: { code: 'validation_failed' } });
  });

  it('compares passcodes exactly', () => {
    expect(samePasscode('abc123', 'abc123')).toBe(true);
    expect(samePasscode('abc124', 'abc123')).toBe(false);
    expect(samePasscode('abc1234', 'abc123')).toBe(false);
  });
});
