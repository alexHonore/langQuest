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
- **Not measured:** voice. The four voice requests (two voices, two transcriptions) were refused before reaching a
  model (HTTP 402, account credit), so no figure below includes text-to-speech or speech-to-text.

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

## Verified request shapes

Sent to the live API and answered on 2026-12-25, each as a stream:

- `openai/gpt-6-luna` and `anthropic/claude-haiku-5.5` with `reasoning: { effort: 'none' }` and a strict
  `response_format` JSON schema.
- `anthropic/claude-sonnet-5.5` and `google/gemini-3.8-flash` reject `effort: 'none'` (OpenRouter's catalog marks
  their thinking as mandatory).
- A streamed answer carries its `usage` (tokens and `cost`) in its last event without being asked for it: all 21
  answers of the test did, so a reply read as a stream is recorded with its real cost.

## Open

- The two voices and both transcription models, once the account has credit: time to first audio is the larger part
  of what a learner waits for in a spoken call, and it is not in these figures.
- Hints on GPT 6 Luna (0.87 s in one try, against 2.2–2.75 s on Haiku): a few more tries before changing the route.
- The language guard: 8 of 12 ordinary Russian lines were "inconclusive" for its heuristic, so most call replies also
  pay for the verifier model. It now runs beside the rest of the reply, not before it; its own latency is unmeasured.
- Busy hours, a learner's own network, and the Workers AI model called directly from the game Worker.
