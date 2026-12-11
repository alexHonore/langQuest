/**
 * Temporary tester access (`POST /v1/tester/unlock`), while the app has no public sign-up: a shared passcode, held only
 * by the Worker (`TESTER_PASSCODE`), opens the app. A right passcode creates a fresh, confirmed tester account for the
 * device that asked (marked `app_metadata.tester`) and answers its session, so live calls and checked speaking work
 * without an email. Three wrong passcodes from one client (hashed IP) within eight hours lock that client out until
 * eight hours after the third; a right one clears its count.
 *
 * Wrong and locked are answers (200, `status`), not errors: the app says how many tries are left or when to come back.
 * An unset passcode is `capability_unsupported`: the door stays shut rather than open.
 */
import {
  TESTER_LOCKOUT_HOURS,
  TESTER_MAX_FAILED_ATTEMPTS,
  TesterUnlockRequestSchema,
  TesterUnlockResponseSchema,
  type TesterUnlockResponse,
} from '@langquest/contracts';
import { sha256Hex } from '@langquest/telemetry/privacy';
import type { DefineRoute } from '../../app';
import type { ApiEnv } from '../../env';
import { problem, respondOk } from '../../http/envelope';
import { parseBody } from '../../http/validate';
import type { DbClient } from '@langquest/db/client';

export const TESTER_LOCKOUT_MS = TESTER_LOCKOUT_HOURS * 60 * 60 * 1000;

export interface TesterSession {
  accessToken: string;
  refreshToken: string;
  expiresAt: string;
}

/** Where the failed tries are kept and tester accounts are made: Postgres + Supabase Auth, or a fake in tests. */
export interface TesterAccess {
  /** Times of the client's failed tries since [since], newest first. */
  failuresSince(clientKey: string, since: Date): Promise<Date[]>;
  recordFailure(clientKey: string, at: Date): Promise<void>;
  /** Forgets the client's failed tries (a right passcode), and everyone's that are past the window. */
  clearFailures(clientKey: string, before: Date): Promise<void>;
  createTester(uiLocale: string | undefined): Promise<TesterSession>;
}

/** Compares in time independent of where the two differ (both are hashed first, so lengths never leak either). */
export function samePasscode(given: string, expected: string): boolean {
  const a = sha256Hex(`tester-passcode|${given.trim()}`);
  const b = sha256Hex(`tester-passcode|${expected.trim()}`);
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0 && a.length === b.length;
}

/** The decision, apart from HTTP: what a try with [passcode] answers for [clientKey] at [now]. */
export async function unlock(
  access: TesterAccess,
  input: { passcode: string; expected: string; clientKey: string; uiLocale?: string; now: Date },
): Promise<TesterUnlockResponse> {
  const since = new Date(input.now.getTime() - TESTER_LOCKOUT_MS);
  const failures = await access.failuresSince(input.clientKey, since);
  if (failures.length >= TESTER_MAX_FAILED_ATTEMPTS) {
    // Newest first: the lock runs eight hours from the try that used up the last attempt.
    return {
      status: 'locked',
      retryAt: new Date(failures[0]!.getTime() + TESTER_LOCKOUT_MS).toISOString(),
    };
  }
  if (!samePasscode(input.passcode, input.expected)) {
    await access.recordFailure(input.clientKey, input.now);
    const left = TESTER_MAX_FAILED_ATTEMPTS - failures.length - 1;
    if (left <= 0)
      return {
        status: 'locked',
        retryAt: new Date(input.now.getTime() + TESTER_LOCKOUT_MS).toISOString(),
      };
    return { status: 'wrong', attemptsLeft: left };
  }
  await access.clearFailures(input.clientKey, since);
  const session = await access.createTester(input.uiLocale);
  return { status: 'unlocked', ...session };
}

const randomHex = (bytes: number): string =>
  [...crypto.getRandomValues(new Uint8Array(bytes))]
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');

/** Postgres (`tester_passcode_failures`, service role) and Supabase Auth (admin create, then a password grant). */
export function supabaseTesterAccess(
  service: DbClient,
  env: Pick<ApiEnv, 'SUPABASE_URL' | 'SUPABASE_ANON_KEY'>,
  fetchImpl: typeof fetch = fetch,
): TesterAccess {
  return {
    async failuresSince(clientKey, since) {
      const res = await service
        .from('tester_passcode_failures')
        .select('failed_at')
        .eq('client_key', clientKey)
        .gt('failed_at', since.toISOString())
        .order('failed_at', { ascending: false })
        .limit(TESTER_MAX_FAILED_ATTEMPTS);
      if (res.error) throw problem.internal('Could not read passcode tries');
      return res.data.map((r) => new Date(r.failed_at));
    },
    async recordFailure(clientKey, at) {
      const res = await service
        .from('tester_passcode_failures')
        .insert({ client_key: clientKey, failed_at: at.toISOString() });
      if (res.error) throw problem.internal('Could not record the passcode try');
    },
    async clearFailures(clientKey, before) {
      await service.from('tester_passcode_failures').delete().eq('client_key', clientKey);
      await service.from('tester_passcode_failures').delete().lt('failed_at', before.toISOString());
    },
    async createTester(uiLocale) {
      // Never emailed (confirmed on creation); the address only has to be unique. The password never leaves the Worker.
      const email = `tester-${crypto.randomUUID()}@testers.langquest.app`;
      const password = randomHex(32);
      const created = await service.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        app_metadata: { tester: true },
        user_metadata: uiLocale ? { ui_locale: uiLocale } : {},
      });
      if (created.error || !created.data.user)
        throw problem.provider('Could not create the tester account');
      const res = await fetchImpl(new URL('/auth/v1/token?grant_type=password', env.SUPABASE_URL), {
        method: 'POST',
        headers: { apikey: env.SUPABASE_ANON_KEY, 'content-type': 'application/json' },
        body: JSON.stringify({ email, password }),
      });
      if (!res.ok) throw problem.provider('Could not sign the tester account in');
      const json = (await res.json()) as {
        access_token: string;
        refresh_token: string;
        expires_at?: number;
        expires_in?: number;
      };
      const expiresAt = json.expires_at
        ? new Date(json.expires_at * 1000)
        : new Date(Date.now() + (json.expires_in ?? 3600) * 1000);
      return {
        accessToken: json.access_token,
        refreshToken: json.refresh_token,
        expiresAt: expiresAt.toISOString(),
      };
    },
  };
}

export function registerTesterRoutes(
  define: DefineRoute,
  options: { access?: TesterAccess; now?: () => Date } = {},
): void {
  // Keyed by client (hashed IP) on the `auth` bucket too: guessing is what this route has to slow down.
  define('testerUnlock', { rate: 'auth', rateKeyBy: 'client', idempotent: false }, async (c) => {
    const body = await parseBody(c, TesterUnlockRequestSchema);
    const config = c.get('config');
    const expected = config.env.TESTER_PASSCODE;
    if (!expected) throw problem.unsupported('Tester access is not open on this deployment');
    const s = c.get('services')!;
    const access = options.access ?? supabaseTesterAccess(s.service, config.env);
    const result = await unlock(access, {
      passcode: body.passcode,
      expected,
      clientKey: c.get('clientKey'),
      uiLocale: body.uiLocale,
      now: (options.now ?? (() => new Date()))(),
    });
    if (result.status !== 'unlocked')
      s.log.warn('tester.unlock_refused', { status: result.status });
    return respondOk(c, TesterUnlockResponseSchema.parse(result));
  });
}
