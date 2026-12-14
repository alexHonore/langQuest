import { createClient } from '@supabase/supabase-js';
import type { Database } from '@langquest/db/database.types';
import { publicEnv } from '@/src/lib/env';

// The portal shares the learner origin. Keep staff credentials in this tab,
// separate from the learner's Supabase session. Only the short-lived PKCE
// verifier must be available to the new tab opened by a sign-in link.
const env = publicEnv();
const storageFor = (key: string) =>
  key.endsWith('-code-verifier') ? window.localStorage : window.sessionStorage;
export const client = createClient<Database>(
  env.NEXT_PUBLIC_SUPABASE_URL,
  env.NEXT_PUBLIC_SUPABASE_ANON_KEY,
  {
    auth: {
      storageKey: 'langquest-studio-v1',
      flowType: 'pkce',
      storage: {
        getItem: (key) => storageFor(key).getItem(key),
        setItem: (key, value) => storageFor(key).setItem(key, value),
        removeItem: (key) => storageFor(key).removeItem(key),
      },
    },
  },
);

export async function browserAccessToken() {
  return (await client.auth.getSession()).data.session?.access_token ?? null;
}

export async function staffMember() {
  const result = await client.auth.getUser();
  if (result.error || !result.data.user) throw new Error('signin');
  const user = result.data.user;
  if (!user.email_confirmed_at || !user.email) throw new Error('norole');
  const roles = await client.from('user_roles').select('role,expires_at').eq('user_id', user.id);
  if (roles.error) throw new Error('unavailable');
  const active = roles.data.filter((r) => !r.expires_at || Date.parse(r.expires_at) > Date.now());
  const role = active.some((r) => r.role === 'super_admin')
    ? 'super_admin'
    : active.some((r) => r.role === 'admin')
      ? 'admin'
      : null;
  if (!role) throw new Error('norole');
  return { email: user.email, id: user.id, role };
}
export type Staff = Awaited<ReturnType<typeof staffMember>>;
