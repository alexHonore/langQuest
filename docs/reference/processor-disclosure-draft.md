# Third-party processor disclosure: DRAFT for counsel review

> **DRAFT. Not legal advice and not learner-facing.** This is an engineering inventory of the third parties the
> LangQuest code actually calls, what learner data each one receives on those code paths, and what each provider's
> own published policy says about region and retention. It is an input for counsel (traceability **R-11-11**:
> "counsel consulted before broad release") and for the learner-facing disclosure (R-11-05). Policy facts were read
> on **2026-10-20** from the URLs cited. "To confirm" means the fact could not be verified from an official source on
> that date. Nothing marked that way should be published as fact.
>
> **Still needed:** a learner-facing disclosure screen (or privacy-notice section) listing these processors, regions
> and retention. The mobile app is owned by another work session, so no screen was built here; see §6.

Written 2026-10-20 from the repository at that date. Requirement R-11-05: "Provider disclosure: third-party AI
processors, data regions and actual retention policies".

Added 2026-12-25: the Balade à Moscou game Worker (`apps/api/moscow-pilot`, deployed as `langquest-moscow-pilot`),
which this inventory did not cover. Its conversation replies and spoken lines go through OpenRouter (§3.1) to the
models listed in §3.2. It also calls **Cloudflare Workers AI**: with the learner's voice for every spoken answer,
and with the conversation when OpenRouter does not write the reply (§2 row 4, §3.2, §3.4, §5). These entries
describe `master` at `58544aff` (2026-12-26), where the game asks OpenRouter first. `docs/HANDOFF.md` records that
change as live only once the Workers are deployed, at the owner's go-ahead; the earlier build asks Workers AI for
every reply (§3.4). Cloudflare's pages for Workers AI were read on 2026-12-25; no other policy page was read again.
Nothing else was re-checked: every other entry still describes 2026-10-20.

## 1. Method

- **Code search**:
  - `packages/ai` (OpenRouter client, reasoner, speech adapters, voice registry, default model profiles);
  - `apps/api` (routes and services);
  - `apps/jobs`;
  - `packages/telemetry` (sinks);
  - `apps/mobile/package.json`;
  - every hard-coded external URL in `apps/*/src`, `packages/*/src` and `scripts/src`.
- **Models actually routed**:
  - `DEFAULT_PROFILES` in `packages/ai/src/profiles.ts`. All 12 `ai_model_profiles` rows on the local stack are
    `enabled = false`, so the package defaults are what runs.
  - The TTS voice registry in `packages/ai/src/speech/voices.ts`.
- **Upstream observed**: a read-only query of `ai_requests.redacted_log->>'provider'` on the local stack
  (2026-10-19/20). This is the provider OpenRouter selected for each text call.
- **Policies**: the providers' official pages, linked in each row with the date read.
- **Game Worker and Workers AI (added 2026-12-25, re-read 2026-12-26 at `58544aff`)**: what is sent was read from
  code, in `apps/api/moscow-pilot` (`worker.mjs`, `speech.mjs`, `budget.mjs`, `wrangler.toml`), the game's client
  (`apps/mobile_flutter/lib/features/games/moscow`, `lib/core/backend/moscow_usage.dart`,
  `lib/core/learning/learner_brief.dart`) and the budget check (`apps/api/src/lib/moscow-budget.ts`). No model was
  called for this inventory and the hosted `ai_requests` ledger was not queried. One request went to the game
  Worker's public `GET /health`, which calls no model. Which build of the game Worker is deployed was not checked.

## 2. Summary

| # | Processor | Role | Status today | Learner data received (code paths) | Data region (provider policy) | Retention (provider policy) |
|---|---|---|---|---|---|---|
| 1 | **OpenRouter, Inc.** | AI gateway for every LLM, STT and TTS call | Active (live key in local env; Worker secret not set in production) | Learner speech audio, learner utterance text, conversation context, a pseudonymous learner id (§3.1) | Personal data may be transferred to its US servers and to other countries outside the EEA/UK ([privacy policy](https://openrouter.ai/privacy), "Last Updated: August 31, 2026", read 2026-10-20). Optional EU or US in-region routing on Business/Enterprise plans ([privacy and logging](https://openrouter.ai/docs/features/privacy-and-logging)). | "OpenRouter does not store your prompts or responses, unless you opt in"; request metadata (token counts, latency) is stored ([data collection](https://openrouter.ai/docs/guides/privacy/data-collection), read 2026-10-20). Fixed retention periods for account data and logs: to confirm (none stated). |
| 2 | **Upstream model providers chosen by OpenRouter** | Inference | Active through #1 | Whatever OpenRouter forwards for the task (§3.2) | Per provider (§3.2) | Per provider (§3.2) |
| 3 | **Supabase** | Postgres database and Auth | Local Docker only; hosted project not created (B-SUPABASE) | Everything the app stores about a learner (§3.3) | Project region is chosen at creation and determines where primary project data is stored ([regions](https://supabase.com/docs/guides/platform/regions), read 2026-10-20). Region not yet chosen. | Supabase acts "primarily as a processor" for customer data under its DPA ([privacy](https://supabase.com/privacy), read 2026-10-20). Retention is what LangQuest configures (§4). Post-deletion retention: to confirm in the DPA. |
| 4 | **Cloudflare** | Workers (API runtime and logs); R2 (media), KV and Queues optional; **Workers AI** (model inference for the Balade à Moscou game, called from a second Worker, the game server `langquest-moscow-pilot`) | Worker deployed but unconfigured; R2 not enabled (B-R2); KV not created; Queues unused. **Workers AI (2026-12-25): active.** The game Worker binds `AI` (`apps/api/moscow-pilot/wrangler.toml`), the production web build is pointed at that Worker (`Dockerfile`), and its public `GET /health` answered 200 with `"available":true` on 2026-12-25. Which build is deployed: to confirm. `docs/HANDOFF.md` records the 2026-12-26 change (OpenRouter asked first for a reply) as live only once the Worker is deployed, at the owner's go-ahead | All API traffic including client IP; structured logs with learner text redacted; opt-in learner recordings and TTS cache in R2 once enabled (§3.4). **Workers AI, in Balade à Moscou:** the learner's recorded voice, for every spoken answer. Also the conversation, whenever Workers AI writes the reply: the learner's words (typed, or transcribed from their voice) and up to five recent turns; on `master` also their level and the wording of up to 22 course lines they have said. Workers AI writes every reply on the earlier build, and on `master` only when OpenRouter does not (§3.4) | Workers run on Cloudflare's network. R2 bucket location is automatic or set by hint ("best effort") unless an `eu` or `us` jurisdiction is chosen at creation, which "guarantee[s] objects in a bucket are stored within a specific jurisdiction" ([R2 data location](https://developers.cloudflare.com/r2/reference/data-location/), read 2026-10-20). **Workers AI:** where inference runs is **to confirm**. The data-usage page does not say, and Cloudflare lists Workers AI as "Not compatible" with Regional Services, the feature that "[c]ontrols which Cloudflare data centers can decrypt and process your HTTPS traffic" ([product compatibility](https://developers.cloudflare.com/data-localization/compatibility/), modified 2026-12-18, read 2026-12-25). | Workers Logs: 3 days (Free) and 7 days (Paid) ([Workers Logs](https://developers.cloudflare.com/workers/observability/logs/workers-logs/), read 2026-10-20). R2 objects persist until LangQuest deletes them. Cloudflare's own retention of request metadata: to confirm. **Workers AI:** "For standard inference requests that do not invoke a stateful feature, Cloudflare does not retain inputs or outputs after they are no longer needed to process the request and deliver the response, subject to the limited exceptions below"; "Cloudflare does not use Customer Content processed by Workers AI to train AI models" ([Workers AI data usage](https://developers.cloudflare.com/workers-ai/platform/data-usage/), modified 2026-10-16, read 2026-12-25). How long the exceptions and the "operational metadata" are kept, and whether these statements bind for LangQuest's account: to confirm (§3.4). |
| 5 | **Microsoft Azure AI Speech** | Phoneme-level pronunciation assessment | **Not configured** (no `AZURE_SPEECH_KEY`, B-AZURE). Code path exists. | 16 kHz PCM WAV of the learner's attempt plus the reference text (§3.5) | The region of the Speech resource (`AZURE_SPEECH_REGION`; endpoint `https://<region>.stt.speech.microsoft.com`) | "When doing real-time speech to text, fast transcription, pronunciation assessment, and speech translation, Microsoft does not retain or store the data provided by customers" ([Speech to text data, privacy, and security](https://learn.microsoft.com/en-us/azure/ai-foundry/responsible-ai/speech-service/speech-to-text/data-privacy-security), ms.date 2026-03-31, read 2026-10-20) |

**Not processors today:** they are present in code or configuration, but no learner data reaches them.

| Service | Why it receives no learner data |
|---|---|
| Resend | `RESEND_API_KEY` is "not wired yet" (`.env.example`). The planned use is Supabase Auth SMTP, which would send the learner's e-mail address and auth e-mails. `createResendAlertTransport` exists for operator alerts but no app constructs it. |
| PostHog | `PostHogSink` (default host `https://eu.i.posthog.com`) exists in `packages/telemetry/src/sinks.ts`, but no app constructs it. |
| Sentry | Listed in `.env.example`; no SDK is installed. |
| Expo push | `expo-notifications` is used only to request permission (`apps/mobile/src/app/account/notifications.tsx`). No push token is sent and no server calls Expo's push service. |
| Expo EAS Build, App Store, Google Play | Build and distribution only. No API path sends learner data to them; store-side analytics are outside this inventory (to confirm with counsel). |
| Cloudflare API (`api.cloudflare.com`) | Used only by the optional Queues pull consumer (`apps/jobs/src/queue/cloudflare-queues.ts`), with job ids, no learner content. Not enabled. This row is about that REST host only. Workers AI is not called through it but through the game Worker's `AI` binding, and Workers AI does receive learner data (row 4, §3.4). |

## 3. Detail per processor

### 3.1 OpenRouter (gateway)

**Code:**

- `packages/ai/src/openrouter/client.ts` (`https://openrouter.ai/api/v1`, endpoints `/chat/completions`,
  `/audio/transcriptions`, `/audio/speech`);
- `packages/ai/src/reasoner.ts`;
- `apps/api/src/services/ai.ts`;
- routes `apps/api/src/routes/speech/{speech,conversation}.ts` and `routes/learner/missions.ts` (meaning assessment);
- `apps/jobs` (transcription, content generation, metadata inference) and `scripts` (content factory).

**Learner data sent:**

| Code path | Sent to OpenRouter |
|---|---|
| `POST /v1/speech/transcribe`, conversation turns with audio | The learner's recorded audio clip (base64 JSON or multipart) and the target locale |
| Conversation turn: character agent (`packages/ai/src/prompts/builders.ts`, `character.turn`) | The learner's utterance text ("Learner just said"), the character's previous line, a running conversation summary, relationship memory, mission scene and objectives, target variety, source language and learner level. Since the level-aware partner (MASTER_SPEC §3.2): the wording of up to 22 published course lines this learner has already said (`learnerPhrases`; the app sends ids, the API reads the wording from the published course, so no text written by a learner travels this way); the `hint` help carries the same lines. The builder adds no learner name or e-mail. |
| Evaluator and summariser (`packages/ai/src/conversation/*`) | Learner turns for structured observations and the session summary |
| Mission evaluation / meaning assessment (`packages/ai/src/semantic/meaning.ts`) | The learner's answer text and the expected intent |
| `POST /v1/speech/synthesize`, character voice | Character text only (no learner content) |
| `POST /v1/speech/pronunciation-assess` (reference-comparison mode) | The learner's clip for STT against a published reference |
| Balade à Moscou, free conversation (added 2026-12-25): `/chat` of the game Worker (`apps/api/moscow-pilot/worker.mjs`), model `openai/gpt-6-luna`, with that Worker's own `OPENROUTER_API_KEY` secret | The learner's words (typed, or the transcript of their take), up to five previous lines of the exchange, the resident's role, the learner's level and the wording of up to 22 published course lines they have said (ids from the app, wording from the Worker's copy of the course). No `user` field, account id or device id. Asked of `openai/gpt-6-luna` first. When OpenRouter gives no usable reply within 4.5 seconds, when the Worker has no key, or for ten minutes after OpenRouter refuses the key or the account's credit, the same messages go to Cloudflare Workers AI (§3.4). The earlier build sends them to Cloudflare only; which build is deployed: to confirm (§3.4). |
| Balade à Moscou and course audio (added 2026-12-25): `/turn-audio` and `/course-audio` of the game Worker (`apps/api/moscow-pilot/speech.mjs`), model `google/gemini-3.8-flash-tts`, with that Worker's own `OPENROUTER_API_KEY` secret. Without that secret neither route sends anything to OpenRouter (the Worker answers 503); whether it is set on the deployed Worker: to confirm | `/turn-audio`: the Russian reply or suggested answer that the game's model has just written for this learner (300 characters at most, signed by the Worker for one hour), a voice name and fixed reading instructions. This is generated text, not the learner's own words, though it answers them and can repeat them. The audio is returned for the turn and not stored. `/course-audio`: authored course text only (approved Moscow lines, course vocabulary, narration prompts); the rest of the learner app uses this route too. Neither request carries a learner identifier or a `user` field. |

**Identifiers:** the reasoner sends `user: <pseudonym>`, where the pseudonym is
`pseudonymizeLearnerId(userId, LEARNER_PSEUDONYM_SALT)` (`apps/api/src/services/ai.ts`; `packages/telemetry/src/privacy.ts`).
This is an HMAC-derived pseudonym, never an e-mail. Log lines redact learner text (`redactChatRequest`).

**Zero data retention.** The client supports OpenRouter routing preferences (`provider`, for example
`{ zdr: true }`, `client.ts`), but **no caller sets them today**. OpenRouter documents that `zdr: true` routes "only
to endpoints that have a Zero Data Retention policy", and that the same can be enforced account-wide in privacy
settings ([ZDR](https://openrouter.ai/docs/guides/features/zdr), read 2026-10-20). Whether the LangQuest OpenRouter
account has ZDR or "no training" enabled: **to confirm** (owner dashboard).

### 3.2 Upstream model providers (selected by OpenRouter per request)

OpenRouter forwards the request to a provider hosting the requested model, and may fall back between providers. The
upstream is therefore decided per request, not by LangQuest. For text tasks the chosen upstream is recorded in
`ai_requests.redacted_log->>'provider'`. Speech calls do not record it.

The last two rows are the exception (added 2026-12-25): the game Worker calls those two models on Cloudflare Workers
AI, not through OpenRouter (§3.4). They are listed here so that every model that receives learner data is in one
table.

| Model id (`packages/ai/src/profiles.ts`, `speech/voices.ts`) | Tasks | Upstream observed (local ledger 2026-10-19/20) | Upstream policy (region, retention) |
|---|---|---|---|
| `anthropic/claude-sonnet-5.5`, `anthropic/claude-haiku-5.5` | character dialogue, learner evaluation, scene planning, source explanation, meaning assessment, language-quality check, content generation | **`Azure`** (5 rows with an upstream recorded; 6 earlier rows have none) | Anthropic itself, when it is the upstream: "we automatically delete inputs and outputs on our backend within 30 days of receipt or generation". Exceptions: longer-retention services, agreements, Usage Policy enforcement (flagged content "for up to 2 years") and law ([Anthropic privacy center](https://privacy.claude.com/en/articles/7996866-how-long-does-anthropic-store-my-organizations-data), updated 2026-07-01, read 2026-10-20). **When the upstream is Microsoft Azure, as observed: Azure's terms for hosted Claude models apply. Region and retention to confirm.** |
| `google/gemini-3.8-flash`, `google/gemini-3.5-flash-lite`, `google/gemini-3.5-transcribe`, `google/gemini-3.8-flash-lite-tts` | dialogue and evaluation fallbacks, meaning assessment, language-quality check, STT, TTS | `Google` (1 row) | Gemini API paid services: Google "doesn't use your prompts … or responses to improve our products"; it "logs prompts and responses for a limited period of time, solely for detecting and preventing violations"; data "may be stored transiently or cached in any country in which Google or its agents maintain facilities" ([Gemini API terms](https://ai.google.dev/gemini-api/terms), last modified 2026-04-28, read 2026-10-20). Whether OpenRouter's "Google" upstream is AI Studio or Vertex AI: to confirm. The length of the abuse-logging period: to confirm. |
| `openai/gpt-6-luna` | character dialogue (the default for calls since 2026-11-11, `docs/provider-matrix/dialogue-models-2026-11-11.md`); Balade à Moscou replies | `OpenAI` (all 9 answered requests of the 2026-12-25 speed test) | OpenAI's API policy when OpenAI is the host: region and retention **to confirm** (not read for this draft) |
| `deepseek/deepseek-v4.1-flash` | fallback for dialogue, evaluation, meaning, scene planning, explanation | not observed | Depends on which host OpenRouter picks. If DeepSeek itself: its privacy policy says "we directly collect, process and store your Personal Data in People's Republic of China" and keeps inputs "for as long as you have an account" ([DeepSeek privacy policy](https://cdn.deepseek.com/policies/en-US/deepseek-privacy-policy.html), last updated 2026-02-10, read 2026-10-20). That is the consumer policy; the API terms are to confirm. **Counsel flag: possible transfer of learner text to the PRC on fallback.** |
| `openai/whisper-large-v3` | STT, transcription alignment | not recorded (speech) | Inference host chosen by OpenRouter: **to confirm**. OpenAI's API policy applies only if OpenAI is the host. |
| `elevenlabs/scribe-v2`, `elevenlabs/eleven-flash-v2.5`, `elevenlabs/eleven-v3` | STT and alignment fallbacks, TTS | not recorded | ElevenLabs' privacy policy says personal information "will be transferred to the United States for storage". It does not cover data processed through business customers, whose contracts govern ([ElevenLabs privacy policy](https://elevenlabs.io/privacy-policy), updated 2026-10-09, read 2026-10-20). Through OpenRouter, the OpenRouter–ElevenLabs terms apply: to confirm. Training on API inputs under those terms: to confirm. |
| `microsoft/mai-voice-2.1-flash` | TTS | not recorded | Host and retention: to confirm |
| `hexgrad/kokoro-82m` | TTS (open-weights model) | not recorded | Inference host chosen by OpenRouter: to confirm |
| `google/gemini-3.8-flash-tts` (`apps/api/moscow-pilot/speech.mjs`; added 2026-12-25) | TTS for the spoken lines of Balade à Moscou and for course audio (§3.1). No learner-written text | not recorded (speech) | The Gemini row above applies if Google is the host. Which host OpenRouter uses for this model: to confirm. |
| `@cf/meta/llama-3.3-70b-instruct-fp8-fast` (**Cloudflare Workers AI, not OpenRouter**; `apps/api/moscow-pilot/worker.mjs`; added 2026-12-25) | The resident's reply in a free conversation of Balade à Moscou (`/chat`) when OpenRouter does not write it: `openai/gpt-6-luna` above is asked first on `master`. In the earlier build (§3.4), every reply. Receives the same messages: the learner's words, up to five recent turns, the resident's role prompt and, on `master`, the learner's level and the wording of up to 22 course lines (§3.4) | Nothing to observe: no gateway picks a host. Cloudflare's model page marks the model "Cloudflare-hosted". The budget ledger is written with `provider = cloudflare` (`apps/api/src/lib/moscow-budget.ts`); the hosted ledger was not queried. | Cloudflare's Workers AI terms (§3.4). The [model page](https://developers.cloudflare.com/workers-ai/models/llama-3.3-70b-instruct-fp8-fast/) shows "Zero data retention: Yes" (read 2026-12-25). Region: **to confirm**. `meta` in the id names the publisher of the model, not the host; whether the publisher sees any input: to confirm (§3.4). The page links Meta's Llama 3.3 licence as the model's "Terms and License": not read, to confirm. |
| `@cf/openai/whisper-large-v3-turbo` (**Cloudflare Workers AI, not OpenRouter**; `apps/api/moscow-pilot/worker.mjs`; added 2026-12-25) | Transcription of the learner's recorded voice in Balade à Moscou (`/voice`), in Russian. Receives the learner's voice clip (§3.4) | As the row above: "Cloudflare-hosted" on the model page, `provider = cloudflare` in the budget ledger. | Cloudflare's Workers AI terms (§3.4). The [model page](https://developers.cloudflare.com/workers-ai/models/whisper-large-v3-turbo/) shows "Zero data retention: Yes" (read 2026-12-25). Region: **to confirm**. This is not the route of `openai/whisper-large-v3` above, which goes through OpenRouter. `openai` in the id names the publisher of the model, not the host; whether the publisher sees any input: to confirm (§3.4). |

**Learner audio crosses this boundary.** STT models receive learner speech. Voice recordings may be personal or
biometric data. Microsoft's Speech documentation explicitly assigns notice and consent duties for biometric data to
the customer. Counsel to advise. In Balade à Moscou the learner's voice does not go through OpenRouter: it goes to
Cloudflare Workers AI (last row above, §3.4).

### 3.3 Supabase (database and Auth)

**Code:** `packages/db`, `apps/api` (RLS-forwarded JWT plus a service client), `apps/jobs`, `apps/admin`.
**Data held (by table; see `docs/reference/database-diagram.md`):**

- Auth: e-mail and password hash (`auth.users`).
- Account: profile, settings and locale (`profiles`, `account_settings`).
- Learning: enrollments, mastery, reviews, mission attempts and progress, XP, streaks, daily metrics, sync events.
- Conversations: `conversation_sessions` with summaries; `conversation_turns` with learner text, `expires_at` set from
  `speech_retention`.
- Evaluator observations (`learning_observations`).
- Audio: library progress, bookmarks, download manifests.
- `media_assets` rows for opt-in recordings; the bytes go to R2, not Supabase Storage.
- Feedback and moderation incidents.
- `ai_requests`: learner `user_id`, model, cost and a redacted log.
- `audit_logs`: `ip_hash`, a hash of the client key, never the raw IP (`apps/api/src/services/context.ts`).

**Region:** not chosen yet. The project has not been created. Choose it with counsel: Supabase recommends a
specific AWS region rather than a general region grouping when there are data-residency requirements
([regions](https://supabase.com/docs/guides/platform/regions)).

### 3.4 Cloudflare

| Service | Learner data | Code |
|---|---|---|
| Workers (API) | Every request: the bearer token (verified, then forwarded to Supabase), bodies including learner audio clips, and the client IP. The app derives `clientKey = sha256(ip \| anon-key prefix)` for rate limiting; the raw IP is not stored by LangQuest. | `apps/api/src/app.ts` |
| Workers Logs (`[observability] enabled = true`) | Structured log lines with learner text redacted; invocation metadata | `apps/api/wrangler.toml`, `middleware/logging.ts` |
| R2 (`MEDIA`, S3 credentials); not enabled | Opt-in learner recordings (`opt_in_30_days`, `opt_in_until_deleted`; `apps/api/src/routes/speech/speech.ts`), TTS cache, course media | `apps/api/src/services/r2.ts`, `apps/jobs/src/r2.ts` |
| Workers (game server `langquest-moscow-pilot`, Balade à Moscou; added 2026-12-25) | Every game request: the learner's typed words, recent turns, level and the ids of course lines they have said (`/chat`), and the recorded voice clip (`/voice`). On the signed-in path also the account session token and the installation id, which the Worker passes in memory to the main API; neither is stored by the Worker or put in a prompt. Cloudflare's network sees the client IP, as for any Worker; the code does not read it. The Worker reads no database credential. Its one log line says why OpenRouter gave no reply and carries no word of the conversation; its `wrangler.toml` has no `[observability]` block. Durable Object storage holds aggregate counters only. | `apps/api/moscow-pilot/{worker,budget}.mjs`, `wrangler.toml` |
| Workers AI (binding `AI` of the game server; added 2026-12-25) | The learner's recorded voice clip, to `@cf/openai/whisper-large-v3-turbo`, for every spoken answer. The conversation (the same messages as the `/chat` row in §3.1), to `@cf/meta/llama-3.3-70b-instruct-fp8-fast`: on `master` only when OpenRouter does not write the reply; in the earlier build, for every reply. No account id, token or device id in either call. Detail, Cloudflare's published terms and the points to confirm are below the table. | `apps/api/moscow-pilot/worker.mjs` (`speak()`, `/voice`) |
| KV (`RATE_LIMIT`, `IDEMPOTENCY`); not created | Rate-limit buckets keyed by hashed client key or user id. **The idempotency cache stores replayed response bodies**, which can contain learner data, for its TTL. | `apps/api/src/middleware/{rate-limit,idempotency}.ts` |

**Workers AI (added 2026-12-25).** The game server of Balade à Moscou is a second Worker, `langquest-moscow-pilot`
(`apps/api/moscow-pilot`). The production web build of the learner app is pointed at it (`MOSCOW_GUEST_ORIGIN` in the
root `Dockerfile`). It calls two models through its `AI` binding.

On `master` since `58544aff` (2026-12-26) the reply of a free conversation is asked of OpenRouter first (§3.1) and
Workers AI is the safety net. In the earlier build Workers AI writes every reply. `docs/HANDOFF.md` records the new
path as live only once the game Worker and the API Worker are deployed, at the owner's go-ahead, and as not yet seen
on the deployed Workers. Which build is deployed: to confirm (owner). The table describes `master` and says where the
earlier build differs.

| Call in `apps/api/moscow-pilot/worker.mjs` | When | Sent to Workers AI |
|---|---|---|
| `env.AI.run('@cf/meta/llama-3.3-70b-instruct-fp8-fast', …)` in `speak()`, route `/chat` | A turn of a free conversation with a resident (speaking level 5 of the game) whose reply OpenRouter does not write: OpenRouter gives no usable reply within 4.5 seconds, the Worker has no OpenRouter key, or OpenRouter refused the key or the account's credit in the last ten minutes. A reply that fails the Worker's format or language check is asked for once more, the same way, with the same content. In the earlier build: every turn. | The same messages as OpenRouter gets. One system message: the resident's authored role prompt, fixed instructions, a sentence for the level the learner chose in the app, and the wording of up to 22 course lines from the learner's own lessons (16 they say alone, 6 they are still learning). The app sends ids only; the Worker reads the wording from `apps/api/moscow-pilot/phrases.json`, its copy of the course. Then up to five earlier lines of the same conversation, the learner's as `user` and the resident's as `assistant`. Then the learner's latest words: typed, or the transcript of their voice. Each of those lines is cut at 300 characters. Plus `temperature` and `max_tokens`. The earlier build sends one fixed sentence saying that the learner is a beginner in place of the level, and no course lines. |
| `env.AI.run('@cf/openai/whisper-large-v3-turbo', …)`, route `/voice` | Each spoken answer in the game, at every speaking level. At levels 1 to 4 the app compares the transcript with the lesson on the device. At level 5 the transcript becomes the learner's words in `/chat`. | The learner's recording: 16-bit mono WAV at 16 kHz, base64, about 15 seconds at most (the request is capped at 660,000 characters). Plus `language: 'ru'`, `task: 'transcribe'` and `vad_filter: true`. |

Neither call carries an account id, a session token, a device id, an e-mail address or a `user` field. What a learner
types or says is free text and speech, so it can itself contain personal data. The level and the course lines say
where the learner stands in the course, with no identifier attached.

**Guest and signed-in paths.** `/chat` and `/voice` accept two browser origins only: the learner app
(`https://web-languest.tayoo.app`) and the preview origin set as `PILOT_ORIGIN` in the Worker's `wrangler.toml`. The
Worker sends what it receives to the same models on both paths, OpenRouter and Workers AI alike. What differs is who
is known:

- **Signed-in (learner app).** The app adds the account session token and the installation id to its game requests
  (`MoscowClient`, `apps/mobile_flutter/lib/core/backend/moscow_usage.dart`). Before each model call the game Worker
  hands them, with the kind of task, a length and the provider asked, to the main API over a private service binding
  (`MoscowBudget`,
  `apps/api/src/lib/moscow-budget.ts`). The API verifies the session, checks the account, device and global AI
  budgets and writes one `ai_requests` row for the attempt: the learner's `user_id`, the task, the provider and the
  model id (`cloudflare` for a Workers AI call, `openrouter` and `openai/gpt-6-luna` for a reply asked of OpenRouter),
  an estimated cost and a hashed device tag. No prompt, transcript or audio is in that row. A request from the
  learner app without a valid session is refused (401) before any model is called.
- **Guest (preview origin).** A request from the preview origin that carries no token is accepted as a guest
  (`preview` in `apps/api/moscow-pilot/budget.mjs`): no account is involved. All guests share one allowance, and the
  ledger row has no `user_id` and one fixed tag for every guest. Whether that preview site is still online: to
  confirm (owner).

**What LangQuest keeps.** The game Worker stores no recording, transcript, prompt or reply: the transcript and the
reply go back to the app. It does use Durable Objects and R2, but not for these: Durable Object storage holds
aggregate counters only, and the R2 bucket (`COURSE_AUDIO`) holds generated audio of authored course lines only
(`speech.mjs`). Its only log line is written when OpenRouter gives no reply: it carries the reason (a status code,
"too slow") and no word of the conversation; the earlier build has no logging call. The two `AI.run` calls pass no
AI Gateway option.

**Cloudflare's published terms for Workers AI (read 2026-12-25).** Read in full: the data-usage page and the Workers
AI section of the Service-Specific Terms. The other documents were opened only for the clauses quoted, or are named as
the place to look.

- [Workers AI data usage](https://developers.cloudflare.com/workers-ai/platform/data-usage/) (modified 2026-10-16)
  counts inputs ("text prompts, images, and audio") and outputs as Customer Content, and says:
  - retention: "For standard inference requests that do not invoke a stateful feature, Cloudflare does not retain
    inputs or outputs after they are no longer needed to process the request and deliver the response, subject to the
    limited exceptions below";
  - training: "Cloudflare does not use Customer Content processed by Workers AI to train AI models";
  - metadata: Cloudflare "may retain operational metadata", which "may include account and model identifiers,
    timestamps, request and response sizes, token or neuron counts, latency, request source, and normalized status or
    error codes" and "does not include Customer Content";
  - exceptions: Customer Content that Cloudflare "must analyze or retain […] to fulfill our legal obligations or
    commitments" is "not used to train AI models or improve Cloudflare or third-party products or services";
  - storage: content "may be stored" when the customer uses "a Cloudflare storage service, such as R2, KV, Durable
    Objects, or Vectorize, with Workers AI", enables "logging or caching in AI Gateway", writes it "to application
    logs" or uses "an asynchronous or batch feature". The code does none of these with a Workers AI input or output
    (previous paragraph).
- Both model pages mark the model "Cloudflare-hosted" and "Zero data retention: Yes" (links in §3.2).
- The [Service-Specific Terms](https://www.cloudflare.com/service-specific-terms-developer-platform/) (last updated
  2026-12-14), section "Cloudflare Workers AI; AI Gateway", say:
  - that the Data Processing Addendum covers "processing of Inputs and Outputs using Cloudflare-hosted models on
    Workers AI";
  - that "[p]rocessing and retention of Inputs and Outputs associated with Workers AI is described in the Workers AI
    data usage documentation, which Cloudflare may update from time to time";
  - that "Cloudflare may use operational usage data […] and aggregated and/or de-identified statistics, to operate,
    secure, bill for, and improve the AI Platform";
  - that "Cloudflare and model providers may use automated tools to scan Inputs and Outputs for fraud, abuse, security
    threats, and violations of the Agreement".
- The [Data Processing Addendum](https://www.cloudflare.com/cloudflare-customer-dpa/) (version 6.4, effective
  2026-04-03), clause 6.1, anticipates that Cloudflare and its sub-processors "may process outside of the European
  Economic Area […], Switzerland, and the United Kingdom, certain Personal Data protected by European Data
  Protection Laws".

**To confirm for Workers AI.**

1. **Region.** Where the inference for a request runs. The data-usage page does not say, and Workers AI is listed as
   "Not compatible" with Regional Services (§2 row 4). The Data Processing Addendum and Cloudflare's Data
   Localization documentation are the places that would settle it.
2. **The exceptions.** What Cloudflare may analyse or keep for safety, security and legal reasons, and for how long.
   Whether the scanning clause, which names "model providers", reaches Meta or OpenAI for a model that Cloudflare
   hosts. The Service-Specific Terms, the Data Processing Addendum and Cloudflare's
   [Privacy Policy](https://www.cloudflare.com/privacypolicy/) would settle it.
3. **Operational metadata.** How long it is kept (Privacy Policy).
4. **Contract.** Which agreement covers LangQuest's Cloudflare account: the
   [Self-Serve Subscription Agreement](https://www.cloudflare.com/terms/) or an enterprise one. The retention and
   training statements sit in a documentation page that, by the terms, Cloudflare "may update from time to time".
   Counsel to say whether that is commitment enough.
5. **Sub-processors.** Which of Cloudflare's [sub-processors](https://www.cloudflare.com/gdpr/subprocessors/) handle
   Workers AI inputs. The list was not read.
6. **Model licence.** Meta's Llama 3.3 licence and acceptable-use policy, linked from the model page. Not read.
7. **Deployed build.** `GET /health` shows a deployed Worker with its `AI` binding. It does not show which commit
   the Worker runs: the two builds answer it alike. This decides how often the Llama model receives the conversation
   (every reply, or only as the safety net) and whether OpenRouter receives it at all.

### 3.5 Microsoft Azure AI Speech (not configured)

`packages/ai/src/speech/pronunciation.ts` refuses non-WAV input ("Azure scripted assessment requires 16 kHz PCM WAV
input"). It also refuses any locale whose variety differs from the target. When configured it receives the
learner's attempt audio and the reference text. It is enabled only when both `AZURE_SPEECH_KEY` and
`AZURE_SPEECH_REGION` are set (`apps/api/src/lib/course-capabilities.ts`).

## 4. LangQuest's own retention (what the code sets)

| Data | Rule in code | Enforced? |
|---|---|---|
| Conversation turns (text) | `expires_at` = 24 h by default, 30 days for `opt_in_30_days`, never for `opt_in_until_deleted` (trigger `set_conversation_turn_retention`, `070_rls.sql`) | `expires_at` is set. **No purge job deleting expired turns was found** in `apps/jobs` or the migrations (gap; to confirm). |
| Learner recordings | Kept only for `opt_in_30_days` or `opt_in_until_deleted` and only when media storage exists (`retainRecording`, `speech.ts`). `none` and `session` are never stored. | Storage gating yes; 30-day deletion job: **not found** (gap) |
| `RETENTION_POLICY` constants (`packages/telemetry/src/privacy.ts`) | Telemetry events 90 days; daily metrics 730; `ai_requests` 180; learner audio 30; transcripts 365; crash reports 90; audit logs 1825 | Constants only. **No scheduled purge uses them** (gap) |
| Account deletion | `DELETE /v1/me` → `delete_account` RPC deletes the learner's rows and anonymises retained ledgers (cost, audit, safety); the auth user is deleted or banned and anonymised (`apps/api/src/routes/learner/account.ts`) | Yes |
| Export | `GET /v1/me/export` (profile, enrollments, progress, summaries; raw recordings referenced by id) | Yes |

## 5. Open items for counsel (R-11-11)

1. **Cross-border transfers:** US (OpenRouter, ElevenLabs, likely Supabase and Cloudflare defaults), "any country"
   (Google), and the **PRC if the DeepSeek fallback is served by DeepSeek**. Decide whether to drop the DeepSeek
   fallback or to enforce ZDR/no-training routing (`provider: { zdr: true }` is supported by the client but unused).
   **Workers AI (added 2026-12-25):** learner text and voice from Balade à Moscou are processed by models that
   Cloudflare hosts, with no region stated and none that can be pinned through Regional Services (§2 row 4, §3.4).
   Confirm where that inference runs and which transfer mechanism of Cloudflare's Data Processing Addendum applies.
   On `master` the game's conversation goes first to `openai/gpt-6-luna` through OpenRouter (§3.1): the region and
   retention of its host are to confirm as well (§3.2).
2. **Voice data:** learner speech goes to STT upstreams through OpenRouter. Decide whether it is biometric data in the
   target jurisdictions, and what consent is needed. **Added 2026-12-25:** in Balade à Moscou the learner's speech
   goes to Cloudflare Workers AI instead (`@cf/openai/whisper-large-v3-turbo`, §3.4). The game asks for consent
   before the first recording, in a text that names Cloudflare for the transcription and Gemini through OpenRouter
   for the spoken lines (`_VoiceUse.cloudflare` in `apps/mobile_flutter/lib/features/games/moscow/conversation.dart`).
   That text does not say who writes the replies: on `master`, `openai/gpt-6-luna` through OpenRouter first and the
   Llama model on Workers AI as the safety net; in the earlier build, the Llama model alone (§3.4). A typed turn
   reaches them without passing through the dialog. Counsel to say whether the wording is enough.
3. **Children:** a search of `apps/mobile/src`, `apps/api/src` and `packages/contracts/src` found no age gate or
   date-of-birth field. `docs/runbooks/mobile-release.md` lists the age-rating and youth-account decision as open.
   Counsel to advise before broad release (R-11-11 names children's voices).
4. **DPAs and sub-processor lists** to execute or review: OpenRouter, Supabase, Cloudflare, plus the upstreams that
   OpenRouter's terms make sub-processors. For Cloudflare the review now has to cover Workers AI (added 2026-12-25):
   the Data Processing Addendum, the sub-processor list, the "Cloudflare Workers AI; AI Gateway" section of the
   Service-Specific Terms, the Workers AI data-usage page that section relies on for retention, and Meta's Llama 3.3
   licence (links in §3.2 and §3.4).
5. **Retention promises vs. enforcement:** §4 lists constants with no purge job. Do not publish retention periods
   until the jobs exist.
6. **Account settings to confirm on the dashboards** (owner): OpenRouter privacy settings (prompt logging off,
   training opt-out, ZDR); Supabase region; R2 jurisdiction at bucket creation (immutable afterwards). Cloudflare, for
   Workers AI (added 2026-12-25): which agreement and plan the account is on; which build of
   `langquest-moscow-pilot` is deployed (§3.4); that no AI Gateway or log export is attached to it in the dashboard
   (none is set in code); whether the preview origin (`PILOT_ORIGIN`) still serves guests; and whether the game
   Worker's `OPENROUTER_API_KEY` secret is set (on `master` this decides whether the conversation goes to OpenRouter)
   and, if so, whether it belongs to the same OpenRouter account as the main API's, because the OpenRouter privacy
   settings are per account.

## 6. Learner-facing disclosure: still to build

Not built in this change: `apps/mobile` is owned by another session, and learner-facing designs need owner approval
first (`docs/HANDOFF.md` §4). The screen or privacy-notice section needs:

- a plain list of the processors in §2 rows 1–5 (and the upstream families in §3.2), what each receives and why;
- regions and retention **only where §2 and §3 cite a verified source**; "to confirm" items stay out until confirmed;
- the learner's own controls: speech retention choice (`privacy_options.store_speech_recordings`: `none`, `session`,
  `opt_in_30_days`, `opt_in_until_deleted`), export (`GET /v1/me/export`) and deletion (`DELETE /v1/me`);
- the honesty rules: no numeric pronunciation score without an acoustic assessor (ADR-006); no paywall.

The store-listing prerequisites already call for "the §11 provider disclosure (third-party AI processors, regions,
retention)" (`docs/runbooks/mobile-release.md` §4).
