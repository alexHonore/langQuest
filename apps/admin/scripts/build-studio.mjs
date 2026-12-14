// Build a self-contained Linux Node server. Next.js inlines public settings
// into browser bundles, so verify the key type before the build starts.
import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, readdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';

import { env } from './public-env.mjs';
// A Next standalone build can include local .env files. Never bundle them.
if (
  ['.env', '.env.local', '.env.production', '.env.production.local'].some((name) =>
    existsSync(name),
  )
) {
  throw new Error(
    'Run the release build from a clean admin checkout with public settings in the environment.',
  );
}

const next = createRequire(import.meta.url).resolve('next/dist/bin/next');
const result = spawnSync(process.execPath, [next, 'build'], {
  env: { ...env, LANGQUEST_STANDALONE: '1', NEXT_TELEMETRY_DISABLED: '1' },
  stdio: 'inherit',
});
if (result.error) throw result.error;
if (result.status !== 0) process.exit(result.status ?? 1);

const root = join('.next', 'standalone');
const bundle = join(root, 'apps', 'admin');
if (!existsSync(join(bundle, 'server.js'))) throw new Error('No standalone Studio server found.');
cpSync('.next/static', join(bundle, '.next', 'static'), { recursive: true });
// The local design-explorations symlink is not a public Studio asset.
for (const file of readdirSync('public', { withFileTypes: true })) {
  if (!file.isSymbolicLink())
    cpSync(join('public', file.name), join(bundle, 'public', file.name), { recursive: true });
}
console.log('Deploy apps/admin/.next/standalone and start node apps/admin/server.js inside it.');
