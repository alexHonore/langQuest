# LangQuest Studio on the learner website

The [live admin portal](https://web-languest.tayoo.app/admin) serves **Spending**, **Devices**, **Analytics**, **AI models** and **Settings**. The full editorial CMS is a separate Next.js application. Both builds use the same spending and analytics components and the same authenticated API.

## Sign in

Use **Email me a sign-in link** with an existing verified admin account. Open the resulting email in the same browser profile. A staff member who already has a password can use **Use a password**. The form does not create users. The portal keeps the admin session in that tab and stores a short-lived PKCE verifier in the browser for the email callback. It never reads the learner session. Sign-out applies to the current admin session.

Supabase Auth must accept the exact return URL `https://web-languest.tayoo.app/admin/`. The trailing slash lets the callback match the Cloudflare subpath route with a query string. A browser that opens a link in a different profile will not have the verifier. Request another link from the intended browser. Never forward an invitation, login link or code to an operator.

Both `admin` and `super_admin` can read the reports. Both roles can edit model choices. Only a super admin can change limits or block and unblock a device. The API verifies the bearer token and loads current roles from the database for each request. Supabase row-level security protects direct reads of roles and recent audit events. The Worker serves only HTML, JavaScript and CSS. Anyone can load those public assets.

## Release the portal

The existing proxied DNS record for the learner host stays in place. The `langquest-studio-portal` Worker matches only the HTTPS routes `web-languest.tayoo.app/admin` and `web-languest.tayoo.app/admin/*`. The homepage, Flutter bundle and config remain at the existing origin. No new domain, DNS zone or native deployment is required.

1. Use the same public Supabase and API settings as the learner site's `/config.json`. Supply the public anon or publishable key through the build environment. Never supply a service-role key to either Studio build.
2. Confirm the current LangQuest API Worker has the spending endpoints and permits the learner origin. Review its existing bindings before updating that Worker. Deploy API support for `X-Installation-Id` before shipping a newer Flutter build.
3. Build and review the portal. Run the deploy command from a Cloudflare session with Workers Scripts Write on the LangQuest account and Workers Routes Write on the `tayoo.app` zone.

```bash
pnpm install --frozen-lockfile
export NEXT_PUBLIC_SUPABASE_URL=https://sb-languest.tayoo.app
export NEXT_PUBLIC_API_BASE_URL=https://langquest-api.langquest-nsh.workers.dev
export NEXT_PUBLIC_SUPABASE_ANON_KEY="$LANGQUEST_PUBLIC_ANON_KEY"
pnpm --filter @langquest/admin build:portal
pnpm --filter @langquest/admin exec wrangler deploy --dry-run
pnpm --filter @langquest/admin exec wrangler deploy
```

Run the signed-out mobile check against the deployed Worker. The test intercepts the email request locally.

```bash
STUDIO_PORTAL_TEST=1 ADMIN_E2E_BASE_URL=https://web-languest.tayoo.app \
  pnpm --filter @langquest/admin exec playwright test e2e/portal.spec.ts
```

The build writes the Worker entrypoint and its two text modules under `apps/admin/.next/portal`. Build this target last if also producing the standalone Next.js server. Next.js rebuilds its output directory.

## Checks and rollback

- Check the sign-in form on `/admin`, the callback path `/admin/`, the JS and CSS assets and the unchanged learner homepage. Verify both signed-out GET and PUT requests to `/v1/admin/spending` return 401.
- Test email sign-in, password sign-in, refused learner access and a read-only admin on an isolated Supabase stack. Use a test super admin to save limits, check the audit log and confirm a stale edit conflicts. Do not exercise restrictive settings against real learners.
- Roll back the portal by selecting the prior verified version of `langquest-studio-portal`. To take just the portal offline remove only its two exact route patterns. Keep the API's installation header support and limit enforcement while installed clients and active policies depend on them.

## Spending infrastructure

Apply migration 173 following the [database runbook](database.md). It adds an indexed, service-only aggregate for enforcement. If the function is missing, the API and job runner page through the existing ledger instead. They fail closed for other errors when limits apply. Restart each [job runner](jobs.md) on the updated code before relying on a global cap for background submissions. The Worker and job runner have separate release processes.

The latest `spending.policy_saved` audit entry for `ai_spending_policy / monthly-usd` is the active policy. Retain this stream and keep it append-only. A save records the entire policy. Restore a previous value by saving a new revision. A stale editor must refresh and reapply the edit. See the [Studio manual](admin-manual.md) for alert behavior and device attribution. Provider billing controls are independent.

Device blocks use the latest `installation_access` audit entry per device. Retain those entries when archiving the ledger. Test with a disposable installation and confirm that the learner API returns 403 during a block and succeeds again after unblocking.

## Model settings and generation tools

Deploy the API before the browser bundle. Both the listing and configuration endpoints accept `purpose=learner` or `purpose=development`. The browser sends the purpose explicitly. Legacy callers use the original profile for each task. Generation-only tasks retain their original rows. Shared tasks store their independent creation settings in `ai_model_profiles.capabilities.studioDevelopment`, keyed to the same task, variety, source and row ID. Keep this metadata when importing profiles. A disabled learner profile can contain an enabled creation choice.

Release the updated `apps/jobs` runner separately from the Cloudflare Workers. It reloads creation settings for each run. Roll forward the content factory, chapter importer, narration and dialogue scripts together. Configure their server-side `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` and select `LANGQUEST_DB_TARGET=hosted` for hosted settings. Explicit CLI model flags still take priority. Offline runs without database configuration use built-in defaults. Never pass server credentials into a frontend build.

Before regeneration, run the audio scripts with `--dry-run` and review the selected model and clip count. A model change invalidates the generated clip cache and a full rebuild can incur substantial provider costs. No model save automatically rebuilds assets.

## Course answers and learner verification

Keep alternate phrasings in `scripts/src/lib/course-answers.ts`. The course export builds `packages/ai/src/semantic/course-answers.json` from the lesson scripts. Run `pnpm --filter @langquest/scripts export-flutter-content` after edits, then `pnpm --filter @langquest/scripts exec tsx src/export-flutter-content.ts --check` to catch stale files. Review the generated differences before releasing the API. This step has no paid model calls. Never add learner transcripts to the public course files.

Each new recording still goes through speech screening and transcription. A known answer can be checked immediately. An unfamiliar answer may need the learner meaning model. A positive judgement with confidence of at least 0.95 can be reused for up to 24 hours for the same learner, reference, answer, language settings, prompt version and model configuration. The cache stores an opaque keyed digest and a confidence score. Edge entries may be evicted before their expiry.

Check the `speech.verification` logs for the decision path, clarification flag and elapsed milliseconds excluding transcription. Compare `ai_requests` for `meaning_assessment` using the prompt version, redacted attempt index and `output_truncated` error code. Count the initial calls separately from repairs. The standard meaning check has one eight-second time budget and at most one structured output repair. A timeout or an unusable verdict gives an unclear outcome. The learner receives no credit or penalty for it.

## Permanent lesson audio

Flutter first plays published lesson lines and narration from the Supabase `langquest-content` bucket. The API keeps additional approved synthetic clips in the private Cloudflare R2 bucket `langquest-course-audio`, bound as `COURSE_AUDIO`. Keep that binding in production releases. Leave public access off and keep the `clips/` prefix free of expiration rules. The separate `MEDIA` binding is for uploads and recordings.

The API checks the fast edge copy, then R2. Reuse the same clip across learners when text, model, voice, speed and speech instructions match. A new clip is written as binary audio, with its playback metadata, before the API responds. The seven-day edge lifetime has no effect on the R2 copy. If storage fails, the next request can promote the temporary copy. A short reservation in `pending/` limits duplicate synthesis on simultaneous first plays. Check `tts.course_audio_stored`, `tts.course_audio_read_failed` and `tts.course_audio_write_failed` in Worker logs.

When the scripts, lesson text or translations change, run the following from `apps/mobile_flutter` and include the refreshed `apps/api/src/services/narration-phrases.json` in the next API release.

```sh
flutter test --dart-define=WRITE_COURSE_AUDIO=true tool/narration_texts_test.dart
flutter test tool/narration_texts_test.dart
```

These commands list the app's prompts and check the allowlist without making paid API calls. Only approved narration, published phrases and exact scripted dialogue can populate the shared bucket. Arbitrary text, personal turns and learner recordings are excluded.

## Lesson audio in the portal

Open **Lesson audio** at [LangQuest Studio](https://web-languest.tayoo.app/admin). Administrators can estimate a selection. Only a super admin can authorize a batch, resume it, discard it or publish recordings.

1. Choose course languages for full courses, or select individual lessons across courses. Selecting specific lessons narrows the entire batch to those lessons. Choose dialogue, narration, spoken questions and the desired instruction languages. Dialogue always uses the target variety and the course cast.
2. Use **Missing only** for normal work. This checks the published course maps and the private progressive recordings at normal speed. **Regenerate** includes existing clips. Repeated text spoken by the same voice is combined within a batch. Shared prompts can appear in multiple lessons of the same course. **Maximum clips** allows a small trial.
3. **Estimate cost** reads the catalog, model settings and global limits. It makes no provider requests. The amount is in USD using the speech price table, text and voice directions, estimated speaking time and 25 audio tokens per second. The final invoice may differ. Confirm the estimate to start. The server recomputes the plan and refuses stale confirmations.
4. Leave the page open while generating. One shared batch runs at a time. Pause or leave the page to stop after the current request, then refresh and resume when ready. If the provider returns an error, inspect the status before continuing. A submitted clip is never automatically charged twice. A paused batch with playable recordings can use **Finish and review** to leave out the rest.
5. Listen to the most recent samples. **Publish** updates the public course index after writing versioned audio maps. Only successful clips replace previous recordings. **Discard** leaves the published course unchanged and does not reverse provider charges. Staged WAVs use unlisted URLs in the public course bucket. Only approved course text is allowed. Keep learner content out of this workflow.

The API selects the Content creation voice model and records estimated usage from audio duration against global spending with no user, enrollment or device. It checks the global request and spending limits before each new clip. Learner-triggered speech keeps its existing progressive storage and billing rules.

The private R2 bucket stores the current batch in `studio/current.json` and plans, attempt markers and the previous release index under `studio/jobs/<id>/`. The public `langquest-content` bucket serves `audio/studio/<id>/`, voice maps, narration maps and `index.json`. Wait for a portal publication to finish before publishing other course changes. The CLI preserves reviewed audio on unrelated releases. If local chapters or audio conflict, merge the live maps into the updated course before releasing it.

After running the Flutter export above, run these commands from the repository root and include the refreshed `apps/api/src/services/studio-audio-catalog.json` in the Worker release.

```sh
pnpm --filter @langquest/scripts exec tsx src/export-studio-audio.ts
pnpm --filter @langquest/scripts exec tsx src/export-studio-audio.ts --check
pnpm --filter @langquest/api exec vitest run src/__tests__/unit/studio-audio.test.ts
```

## Standalone CMS and first owner

The Next.js CMS includes the content tools and role editor. Run `pnpm --filter @langquest/admin build:studio` with the three public variables above on Linux. Deploy the contents of `apps/admin/.next/standalone` to a Node host. Keep its directory structure and start `node apps/admin/server.js` from the root of that bundle. The full CMS uses password sign-in.

The live project already has an owner. For a new project, confirm the intended owner with the operator, verify the email in Supabase Auth and match the exact user UUID. Do not infer ownership from a hosting login. A trusted database operator can provision the first owner atomically.

```bash
psql -v owner_id="$OWNER_UUID" -v owner_email="$OWNER_EMAIL" -f infra/bootstrap-studio-owner.sql
```

The command checks both identifiers, verification, pending email changes and account status. A previous super-admin grant stops it. The grant and audit entry commit together. Use the CMS role editor for subsequent changes.
