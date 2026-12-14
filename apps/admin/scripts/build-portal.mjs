// The path-mounted Studio shares the Next application's actual spending and
// analytics components. No server keys or private files go into these assets.
import { build } from 'esbuild';
import { compile } from '@tailwindcss/node';
import { Scanner } from '@tailwindcss/oxide';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve, dirname } from 'node:path';
import { createRequire } from 'node:module';
import { env } from './public-env.mjs';

const root = process.cwd();
const out = resolve(root, '.next/portal');
mkdirSync(out, { recursive: true });
const read = (path) => readFileSync(path, 'utf8');
const write = (name, source) => writeFileSync(resolve(out, name), source);
const require = createRequire(import.meta.url);
const result = await build({
  alias: {
    react: dirname(require.resolve('react')),
    'react-dom': dirname(require.resolve('react-dom')),
  },
  entryPoints: ['portal/main.tsx'],
  bundle: true,
  write: false,
  format: 'iife',
  tsconfig: 'tsconfig.json',
  minify: true,
  charset: 'utf8',
  target: 'es2022',
  platform: 'browser',
  define: {
    'process.env.NODE_ENV': '"production"',
    ...Object.fromEntries(
      ['NEXT_PUBLIC_SUPABASE_URL', 'NEXT_PUBLIC_SUPABASE_ANON_KEY', 'NEXT_PUBLIC_API_BASE_URL'].map(
        (key) => ['process.env.' + key, JSON.stringify(env[key])],
      ),
    ),
  },
  plugins: [
    {
      name: 'portal-session',
      setup(builder) {
        builder.onResolve({ filter: /^\.\/supabase\/client$/ }, (args) =>
          args.importer.endsWith('/src/lib/api-browser.ts')
            ? { path: resolve('portal/auth.ts') }
            : null,
        );
      },
    },
  ],
});
const compiler = await compile(read('app/globals.css'), {
  base: resolve(root, 'app'),
  onDependency: () => {},
});
const scanner = new Scanner({
  sources: ['app', 'src', 'portal'].map((folder) => ({
    base: resolve(root, folder),
    pattern: '**/*.{ts,tsx}',
    negated: false,
  })),
});
const css = compiler.build(scanner.scan()) + '\n' + read('portal/portal.css');
write('browser.txt', result.outputFiles[0].text);
write('styles.txt', css);
write(
  'worker.js',
  read('portal/worker.js')
    .replaceAll('__AUTH_ORIGIN__', new URL(env.NEXT_PUBLIC_SUPABASE_URL).origin)
    .replace('__API_ORIGIN__', new URL(env.NEXT_PUBLIC_API_BASE_URL).origin),
);
console.log('Built the /admin Worker in .next/portal.');
