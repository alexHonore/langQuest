# Cloudflare — LangQuest API Worker

The API (`apps/api`) is a single Hono Worker named `langquest-api` (`apps/api/wrangler.toml`). It is the only
process that holds provider secrets: mobile and admin bundles receive the Supabase URL + anon key and the API
base URL, nothing else (spec §4.3, §11).

## Secrets (`wrangler secret put <NAME>` from `apps/api`)

| Secret | Required | Purpose |
|---|---|---|
| `SUPABASE_URL` | yes | Supabase project URL (hosted) or `http://127.0.0.1:54321` locally |
| `SUPABASE_ANON_KEY` | yes | Anon/publishable key; used with the learner JWT so RLS stays in force |
| `SUPABASE_SERVICE_ROLE_KEY` | yes | Service role for server-validated writes (XP, observations, audit, jobs). Never in a client |
| `SUPABASE_JWT_SECRET` | no | Legacy HS256 verification (local stack, older projects). Hosted projects signing with ES256 are verified through JWKS at `/auth/v1/.well-known/jwks.json`; without either, tokens are checked against `/auth/v1/user` |
| `OPENROUTER_API_KEY` | yes for AI | OpenRouter key (text, STT, TTS). Keep the key budget set in the OpenRouter dashboard |
| `AI_SESSION_TICKET_SECRET` | recommended | HMAC secret (≥ 16 chars) for short-lived conversation tickets and worker-proxied media tokens |
| `AZURE_SPEECH_KEY`, `AZURE_SPEECH_REGION` | no | Acoustic pronunciation assessor for the locales it documents; without it the API reports reference-comparison (no numeric scores) |
| `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` | no (until R2 is enabled) | S3-compatible presigning for playback/download URLs and multipart uploads |
| `MEDIA_STREAM_SECRET` | no | Separate HMAC secret for worker-proxied streams (defaults to `AI_SESSION_TICKET_SECRET`) |
| `TESTER_PASSCODE` | no (while testing) | The shared passcode that opens the learner app for testers (`POST /v1/tester/unlock`: a right one makes a tester account for the device; three wrong ones per client lock it for 8 hours). Unset, the route answers `capability_unsupported` and the app says testing is closed. Never in the repository: it is public |

Vars (non-secret, in `wrangler.toml [vars]`): `API_ENV`, `LOG_LEVEL`, `JOBS_BACKEND` (`postgres` default,
`cloudflare_queues` optional), `CORS_ALLOWED_ORIGINS` (comma-separated exact origins; localhost is allowed
automatically in development), `R2_BUCKET`, `R2_PUBLIC_BUCKET`.

## Bindings

- `COURSE_AUDIO` is the private R2 bucket `langquest-course-audio`. It holds approved synthetic lesson speech without automatic expiration. The [release guide](../../docs/runbooks/studio-release.md#permanent-lesson-audio) covers the prompt index and retention.

- `MEDIA` (R2 bucket, optional): direct object access from the Worker — worker-proxied streaming
  (`GET /v1/media/stream/:assetId?t=…`), inline verification of small uploads.
- `RATE_LIMIT`, `IDEMPOTENCY` (KV, optional): cross-isolate abuse-control buckets and idempotent replay cache.
  Without them an in-memory map per isolate is used (still effective against single-source floods).
- `JOBS_QUEUE` (Queue producer, optional; Workers Paid): job notifications when `JOBS_BACKEND=cloudflare_queues`.
  The `processing_jobs` table stays the system of record (ADR-005).

## Deploying the 2026-10-19 API (admin structure routes, stored manifests)

The Worker now serves the promoted admin routes (`/v1/admin/speakers`, `/v1/admin/library/{collections,chapters,lessons}`,
`/v1/admin/content-rights`, `/v1/admin/visual-assets`, `/v1/admin/asset-suggestions`), stores course / audio manifests
in `course_manifests` / `audio_collection_manifests` on publish and persists `conversation_sessions.scope`. These need
migration **120** (`reorder_audio_chapters` / `reorder_audio_lessons` / `revoke_content_rights` RPCs,
`visual_assets.alt_text_translations`, `conversation_sessions.scope`) on the hosted project **before** `wrangler deploy`:

```sh
pnpm --filter @langquest/db migrate            # infra-tayoo db push (Infra Tayoo `languest`) — then pnpm db:types and cross-check
pnpm --filter @langquest/api typecheck && pnpm --filter @langquest/api test
pnpm --filter @langquest/api deploy
```

`DELETE /v1/me` now relies on the `delete_account` RPC (migration 100): without it the route fails closed (500), it never
falls back to a partial delete. `adminVisualAssetRegister` reads the image header from R2 to record real dimensions and
answers `capability_unsupported` when upload storage is unavailable.

## Deployment notes

- The API uses a private R2 binding for course audio. Uploads and presigned URLs still need their separate
  media configuration. Keep learner recordings out of `COURSE_AUDIO`.
- Cloudflare Queues are not created (free plan): keep `JOBS_BACKEND=postgres`; `apps/jobs` polls the table.
- Use the local Supabase stack for development. Production uses the Tayoo instance.

## Local development

```sh
pnpm supabase start                      # Docker; prints keys (`pnpm supabase status -o json`)
cp apps/api/.dev.vars.example apps/api/.dev.vars   # fill in keys
pnpm --filter @langquest/api dev         # wrangler dev → http://localhost:8787
curl -s http://localhost:8787/v1/languages | head -c 300
```

Authenticated calls need a Supabase access token: sign in with the anon key (`POST
{SUPABASE_URL}/auth/v1/token?grant_type=password`) and send `Authorization: Bearer <access_token>`.

## Abuse control vs learner limits

The Worker applies token-bucket rate limits per user/IP for auth-sensitive, AI and admin endpoints
(`src/middleware/rate-limit.ts`). These are **operator-side abuse guards** (credential stuffing, scripted
floods, runaway clients). They are tuned above any human pace, return `429 rate_limited` with `Retry-After`,
and are never surfaced as quotas, credits, meters or "remaining" allowances — LangQuest has none.

## Deploy

```sh
cd apps/api
npx wrangler secret put SUPABASE_URL      # … repeat for every secret above
npx wrangler deploy --env production
```
