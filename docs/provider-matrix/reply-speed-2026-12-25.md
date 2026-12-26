# Reply speed in conversations (2026-12-25)

Question from the owner: a reply through OpenRouter took about 3.4 s. Find the fastest path that keeps the Russian
excellent, and build it.

## Method

- The prompts the app really sends (the level-aware partner: a call with Masha, a hint in that call, four residents
  of Balade à Moscou), each sent once per set-up to the live API and read as a stream. Three moments are timed: the
  first token, the Russian line complete (from then on its voice can start), the whole answer.
- 25 requests sent, 21 answered, $0.002847 in all. Sent from a cloud session between 21:16 and 21:25 UTC, not from a
  learner's network. One to four requests per set-up: read differences under a few hundred milliseconds as noise.
- Every reply was read and judged by hand against the learner's level and phrases. All 16 game answers were accepted
  by the game Worker's own checks at the first try; all 5 call answers passed the call route's schema and guard.
- **Voice was not measured that day.** The four voice requests (two voices, two transcriptions) were refused before
  reaching a model (HTTP 402, account credit), so no figure in Results includes text-to-speech or speech-to-text.
  They were sent the next day: see "Voice (2026-12-26)".

## Results

| What | Set-up | Requests | Russian line ready | Whole answer | Cost per answer |
| --- | --- | --- | --- | --- | --- |
| Call reply | GPT 6 Luna, default (thinks first) | 1 | 2.25 s | 2.59 s | $0.000303 |
| Call reply | GPT 6 Luna, thinking off | 1 | 0.52 s | 1.15 s | $0.000191 |
| Hint in a call | Claude Haiku 5.5, thinking off | 2 | 1.58–2.54 s | 2.20–2.75 s | $0.000221–$0.000224 |
| Hint in a call | GPT 6 Luna, thinking off | 1 | 0.60 s | 0.87 s | $0.000117 |
| Game reply | GPT 6 Luna, default (thinks first) | 1 | 1.36 s | 1.49 s | $0.000174 |
| Game reply | GPT 6 Luna, thinking off | 4 | 0.51–0.79 s | 0.82–1.17 s | $0.000108–$0.000129 |
| Game reply | GPT 6 Luna, thinking off, priority lane (double price) | 1 | 0.52 s | 1.21 s | $0.000224 |
| Game reply | Gemma 4 26B, fastest host on OpenRouter | 4 | 0.34–0.76 s | 0.65–1.76 s | $0.000049–$0.000090 |
| Game reply | Gemma 4 31B, fastest host on OpenRouter | 4 | 0.66–0.68 s | 0.90–1.15 s | $0.000103–$0.000108 |
| Game reply | Gemma 4 26B hosted by Cloudflare, through OpenRouter | 2 | 0.68–1.16 s | 1.69–2.25 s | $0.000086–$0.000094 |

For comparison, from the two prompt-test rounds of the same week: the game's model until now
(`@cf/meta/llama-3.3-70b-instruct-fp8-fast` on Workers AI) took 2.19 s for a whole reply at the median (1.30 to
6.79 s, 24 replies).

## What the figures say

- **The wait was hidden thinking.** GPT 6 Luna and Claude Haiku 5.5 think before they answer unless told not to
  (121 to 226 hidden tokens in these requests). With `reasoning: { effort: 'none' }` the call reply's line was
  complete at 0.52 s instead of 2.25 s, and the reply was the same line.
- **Quality held with thinking off** in this sample: 4 of 4 game replies good, the call reply good. One difference:
  the call reply marked one goal too many as probably done (`introduce`, before the learner gave a name). That is
  the soft tick on screen; the result of a call still comes from the separate evaluation. Watch it over more turns.
- **Gemma 4 was not chosen.** The 26B model on the fastest hosts was the quickest and cheapest, but 2 of its 4
  replies were weak (one only echoed the learner's question, one garbled the directions); hosted by Cloudflare it
  was slower (1.7–2.3 s) and one reply was above a beginner's level. The 31B model wrote 4 good replies of 4 at
  Luna's speed and price, from a single host. Luna was kept because it is already the calls' model (compared over
  three languages in `dialogue-models-2026-11-11.md`): calls and game share one model, one provider and one request
  shape. Gemma 4 31B is the one to try again if cost comes to matter more.
- **The priority lane bought nothing** here at twice the price.
- **Text and voice need not wait for each other.** The line is complete about 0.6 s before the rest of the JSON
  (reading, translation, goals): the voice can start then, and the text can be shown before the voice exists.

## What was built from it

- Call replies and the hint ask for no hidden thinking (`CALL_REASONING_EFFORT`), sent only to models that accept the
  value (`packages/ai/src/openrouter/reasoning.ts`: GPT 6 Luna, Claude Haiku 5.5). Claude Sonnet 5.5 and Gemini 3.8
  Flash refuse `none`, so the dialect courses, where Sonnet answers first, keep their wait.
- The character agent reads its reply while it is written; the voice of the line starts on the draft (at most two
  early voices a turn: one that the guard then rejects is paid for and thrown away).
- `POST /v1/ai/conversation/session/:id/turn` with `stream: true` answers as server-sent events: what was heard,
  the line, the recorded turn, then its voice. The Flutter app shows the line, then the whole reply, and says the
  voice when it arrives. `voice: false` (the Translate help) makes no voice at all.
- Balade à Moscou asks OpenRouter first (`openai/gpt-6-luna`, thinking off, strict schema, 4.5 s of patience), with
  the Workers AI model as the safety net (`apps/mobile_flutter/tool/moscow/README.md`). A key or a credit that
  OpenRouter refuses is left alone for ten minutes, so an empty account costs the game neither time nor records.

## Voice (2026-12-26)

The four requests refused on the 25th, sent at the owner's request once the account had credit: 4 sent, 4 answered,
$0.001262 in all (each cost as OpenRouter reported it). Sent from a cloud session at 05:49 UTC, **one request per
set-up**: single readings, not medians, and the current voice was the first request of the four.

| What | Set-up | First sound received | Whole clip received | Length of the clip | Cost |
| --- | --- | --- | --- | --- | --- |
| Voice of one game line | `google/gemini-3.8-flash-tts` (calls and game today) | 2.54 s | 2.58 s | 2.91 s | $0.0006655 |
| Voice of one game line | `google/gemini-3.8-flash-lite-tts` | 0.44 s | 0.99 s | 3.68 s | $0.0005605 |

| What | Set-up | Text received | Cost |
| --- | --- | --- | --- |
| Transcription of a 3.4 s clip | `openai/whisper-large-v3`, default routing (calls today) | 1.11 s | $0.0000253 |
| Transcription of a 3.4 s clip | `openai/whisper-large-v3-turbo`, `provider: { sort: 'latency' }` | 0.48 s | $0.0000112 |

- The voice request is the game's own (`apps/api/moscow-pilot/speech.mjs`): the line «Это будет стоить триста
  рублей. Хотите что-нибудь съесть?», voice `Orus`, `response_format: 'pcm'`, the Moscow delivery instruction.
- **The current voice arrived all at once, the lighter one as a stream.** `gemini-3.8-flash-tts` sent nothing for
  2.54 s, then the whole clip within 0.04 s (OpenRouter's own record: 2.35 s to the first byte). The lighter voice
  sent sound from 0.44 s on and the whole clip by 0.99 s, about seven times faster than it plays. Both servers hand
  a clip over once it is whole, so today's wait is the "whole clip" column: 2.58 s against 0.99 s in this reading.
  A voice played while it arrives could start near 0.45 s; nothing is built for that.
- **Cost.** Audio out is listed at $9 per million tokens for the current voice and $6 for the lighter one (text in:
  $0.50 for both). The lighter voice said the line more slowly (3.68 s, with a 0.56 s pause between the two
  sentences, against 2.91 s), so its clip cost 16% less, not a third less.
- **The clips were measured, not heard.** Both start without silence, peak at −1.7 dBFS and do not clip. Whether the
  lighter voice sounds as natural and as clear to a learner is for a person to judge: the owner received both clips
  on 2026-12-26.
- **Transcription.** The clip is the course's own recording of «Конечно! А сколько вы обычно пробегаете?»
  (`apps/mobile_flutter/assets/audio/lines/russian-orus-b9ebb350a30bd324.mp3`, as 16 kHz WAV, 3.37 s): a clean
  generated voice, not a learner's. Both models returned every word; they differ in punctuation only (`Конечно.`
  for `Конечно!`; the turbo model wrapped the line in « »). Both requests were billed at DeepInfra's listed price,
  so the routing option probably changed nothing here and the difference is the model. The test sent the plain
  request (JSON body, `language: 'ru'`); the call server asks for word timings (`verbose_json`, multipart), which
  this reading does not cover. The game transcribes on Workers AI, not measured here.
- **Where it leaves a spoken call turn**, adding readings taken separately (providers' time only: not the Worker's
  own work, not the learner's network): transcription 1.1 s, line 0.5 s, voice 2.6 s, so about 4.2 s to the voice
  today, the voice being the largest part. About 2.6 s with the lighter voice, about 2.0 s with the turbo
  transcription as well. The line is on screen after about 1.6 s (1.0 s with the turbo transcription).

## Verified request shapes

Sent to the live API and answered on 2026-12-25, each as a stream:

- `openai/gpt-6-luna` and `anthropic/claude-haiku-5.5` with `reasoning: { effort: 'none' }` and a strict
  `response_format` JSON schema.
- `anthropic/claude-sonnet-5.5` and `google/gemini-3.8-flash` reject `effort: 'none'` (OpenRouter's catalog marks
  their thinking as mandatory).
- A streamed answer carries its `usage` (tokens and `cost`) in its last event without being asked for it: all 21
  answers of the test did, so a reply read as a stream is recorded with its real cost.

## Open

- The voices: one reading each is not enough to change the route. A few tries per voice in alternating order, and
  the owner's ear on the two clips, before `COURSE_VOICE_MODEL` or the game's voice model moves to the lighter one.
- Transcription as the call server asks for it (word timings) and on a learner's own recording: the turbo model was
  faster on one clean clip only.
- Hints on GPT 6 Luna (0.87 s in one try, against 2.2–2.75 s on Haiku): a few more tries before changing the route.
- The language guard: 8 of 12 ordinary Russian lines were "inconclusive" for its heuristic, so most call replies also
  pay for the verifier model. It now runs beside the rest of the reply, not before it; its own latency is unmeasured.
- Busy hours, a learner's own network, and the Workers AI model called directly from the game Worker.
