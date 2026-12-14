const env = process.env;
const anon = env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? '';
function publicKey(key) {
  if (/^sb_publishable_[A-Za-z0-9_-]+$/.test(key)) return true;
  try {
    const parts = key.split('.');
    return (
      parts.length === 3 &&
      JSON.parse(Buffer.from(parts[1], 'base64url').toString()).role === 'anon'
    );
  } catch {
    return false;
  }
}
if (!publicKey(anon))
  throw new Error('Set NEXT_PUBLIC_SUPABASE_ANON_KEY to a public anon or publishable key.');
for (const key of ['NEXT_PUBLIC_SUPABASE_URL', 'NEXT_PUBLIC_API_BASE_URL']) {
  const url = new URL(env[key]);
  if (
    url.username ||
    url.password ||
    url.search ||
    url.hash ||
    (url.protocol !== 'https:' && !['127.0.0.1', 'localhost'].includes(url.hostname))
  ) {
    throw new Error('Provide a public HTTPS URL for ' + key);
  }
}
export { env };
