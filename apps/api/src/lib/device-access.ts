import type { DbClient } from '@langquest/db/client';
import { DbError } from '@langquest/db/errors';
import { sha256Hex } from '@langquest/telemetry/privacy';
import { testerInstallationId } from './installation';

export const DEVICE_ACCESS = 'installation_access';
export type DeviceAccess = { blocked: boolean; accessRevision: string | null };
export const allowed: DeviceAccess = { blocked: false, accessRevision: null };
const state = (row: { id: string; action: string }): DeviceAccess => ({
  blocked: row.action === 'device.blocked',
  accessRevision: row.id,
});

// Access is independent of a dollar limit. Unblocking restores the existing
// rule and cannot increase a budget or reset usage. The first writer wins.
export function accessRevision(id: string, previous: string | null) {
  const hex = sha256Hex('langquest/device/access/' + id + '/' + (previous ?? 'initial'));
  return [
    hex.slice(0, 8),
    hex.slice(8, 12),
    '8' + hex.slice(13, 16),
    '8' + hex.slice(17, 20),
    hex.slice(20, 32),
  ].join('-');
}
export async function deviceAccess(db: DbClient, id: string): Promise<DeviceAccess> {
  const { data, error } = await db
    .from('audit_logs')
    .select('id,action')
    .eq('entity_table', DEVICE_ACCESS)
    .eq('entity_id', id)
    .order('created_at', { ascending: false })
    .limit(1)
    .maybeSingle();
  if (error) throw new DbError(error, 'device.access');
  return data ? state(data) : allowed;
}

export async function deviceAccessList(db: DbClient) {
  const states = new Map<string, DeviceAccess>();
  let offset = 0;
  for (;;) {
    const { data, error, count } = await db
      .from('audit_logs')
      .select('id,entity_id,action', { count: 'exact' })
      .eq('entity_table', DEVICE_ACCESS)
      .order('created_at', { ascending: false })
      .order('id')
      .range(offset, offset + 999);
    if (error) throw new DbError(error, 'device.accessList');
    for (const row of data) {
      if (row.entity_id && !states.has(row.entity_id)) states.set(row.entity_id, state(row));
    }
    offset += data.length;
    if (count !== null && offset >= count) return states;
    if (count === null || !data.length) throw new Error('Incomplete device access history');
  }
}

// Only trusted Supabase app metadata identifies passcode-created devices.
// No email, credentials, or other Auth fields leave the service.
export async function testerRoster(db: DbClient) {
  const devices = new Map<string, string>();
  for (let page = 1; ; page++) {
    const { data, error } = await db.auth.admin.listUsers({ page, perPage: 500 });
    if (error) throw error;
    for (const user of data.users) {
      if (user.app_metadata?.tester === true) devices.set(user.id, testerInstallationId(user.id));
    }
    if (!data.nextPage || !data.users.length) return devices;
  }
}
