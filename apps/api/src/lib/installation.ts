import { decodeJwt } from 'jose';
import { sha256Hex } from '@langquest/telemetry/privacy';
import type { Principal } from '../types';

export interface Installation {
  installation: string;
  platform: string;
}
const uuid = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i;

// The issuer creates exactly one confirmed tester identity per passcode unlock.
// Only a verified Auth app_metadata flag may select this legacy device key.
export const testerInstallationId = (userId: string) =>
  sha256Hex('tester-device:' + userId).slice(0, 32);

/** Use a random installation key, never a hardware fingerprint, token or IP.
 * The user is always the authenticated principal, independent of these tags.
 * Older clients only have a verified session, which can change on sign-in. */
export function identifyInstallation(
  principal: Principal | null,
  id: string | undefined,
  platform: string | undefined,
): Installation | undefined {
  if (!principal) return;
  const label = [
    'flutter-web',
    'flutter-iOS',
    'flutter-android',
    'flutter-ios',
    'web',
    'ios',
    'android',
  ].includes(platform ?? '')
    ? platform!
    : 'unknown';
  if (principal.tester)
    return { installation: testerInstallationId(principal.userId), platform: label + ' (tester)' };
  if (id && uuid.test(id))
    return { installation: sha256Hex('install:' + id.toLowerCase()).slice(0, 32), platform: label };
  try {
    const session = decodeJwt(principal.accessToken).session_id;
    if (typeof session === 'string' && uuid.test(session))
      return {
        installation: sha256Hex('session:' + principal.userId + ':' + session).slice(0, 32),
        platform: label + ' (session)',
      };
  } catch {
    /* Older credentials without a session retain account limits. */
  }
  // A missing identifier must never bypass a configured device ceiling.
  return {
    installation: sha256Hex('unknown:' + principal.userId).slice(0, 32),
    platform: 'unknown',
  };
}
