// This Worker contains only public Studio assets. Authorization is checked by
// Supabase RLS and the LangQuest API on every read and write.
import app from './browser.txt';
import css from './styles.txt';

const html = `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow,noarchive">
<title>LangQuest Studio</title>
<link rel="icon" type="image/png" href="/favicon.png">
<link rel="stylesheet" href="/admin/portal.css">
<script defer src="/admin/portal.js"></script>
</head><body><div id="studio"><noscript>Enable JavaScript to sign in to LangQuest Studio.</noscript></div></body></html>`;

const portal = {
  async fetch(request) {
    const { pathname } = new URL(request.url);
    if (pathname !== '/admin' && !pathname.startsWith('/admin/')) return fetch(request);
    const headers = new Headers({
      'Cache-Control': 'private, no-store',
      'Content-Security-Policy':
        "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; media-src __AUTH_ORIGIN__; connect-src 'self' __AUTH_ORIGIN__ __API_ORIGIN__; base-uri 'none'; form-action 'self'; frame-ancestors 'none'",
      'Referrer-Policy': 'no-referrer',
      'Permissions-Policy': 'camera=(), microphone=(), geolocation=()',
      'X-Frame-Options': 'DENY',
      'X-Content-Type-Options': 'nosniff',
      'X-Robots-Tag': 'noindex, nofollow, noarchive',
    });
    if (request.method !== 'GET' && request.method !== 'HEAD')
      return new Response(null, { status: 405, headers });
    let content;
    if (pathname === '/admin' || pathname === '/admin/') {
      content = html;
      headers.set('Content-Type', 'text/html; charset=utf-8');
    } else if (pathname === '/admin/portal.js') {
      content = app;
      headers.set('Content-Type', 'application/javascript; charset=utf-8');
    } else if (pathname === '/admin/portal.css') {
      content = css;
      headers.set('Content-Type', 'text/css; charset=utf-8');
    } else {
      return new Response(null, { status: 404, headers });
    }
    return new Response(request.method === 'HEAD' ? null : content, { headers });
  },
};

export default portal;
