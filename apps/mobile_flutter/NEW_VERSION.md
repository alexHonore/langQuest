# Web learner editions

The main address `/` and unprefixed routes such as `/#/welcome` open the
adventure experience. Existing `/new-v`, `/new-v/` and `/#/new-v/…` links
open that same experience with the same saved progress.

Use `/classic` or `/classic/` to open the previous version at `/#/classic/`.
Classic deep links use the same prefix, for example `/#/classic/play`.
Switching prefixes in the same tab reloads the app before a different
learner store can be used.

The [Flutter iOS and Android apps](NATIVE.md) open the main adventure directly.
They keep their own local progress and use the same French walkthrough below.

## What is shared

The backend, account session, course enrollments needed for speech checks,
content cache and corrected audio files are shared. The adventure edition
uses separate browser storage for learner progress, activity, calls, reports,
placement and review. It does not restore or upload mission completions.
It can create a server enrollment for a new course. The existing speech and
recording retention settings apply to explicitly submitted speech checks.

## Testing in French

1. Start Russian at `/`. Check that the Latin reading leads,
   with Cyrillic below it. Pick a beginner level and the everyday goal.
2. Enter the first scene. Match the greetings to pictures, then choose the
   words from pictures. Miss one and check that it returns once. Finish
   the set to unlock speaking. At the café, practise the drink and the
   polite request separately before trying the full order. **Passer** skips
   word practice for this visit only. Reopening a completed set goes
   straight to the lesson.
3. Hold the microphone and release to send a spoken answer or confirm a
   local take. Check that taps, cancellations and silent takes send nothing.
   If the recording times out while held, it waits for confirmation.
   Try a quick word such as **Чай** once the mic turns red. Releasing
   before the device starts should show guidance. If a speech request
   fails, **Renvoyer** retries the same recording without opening the mic.
   After five missed replies to one prompt the lesson moves on and flags
   the phrase for review. Silence and failed checks do not use a try.
4. On Home, change the starting level and goal. Choosing a level awards no XP.
   **Mon parcours** links to five conversation milestones. The 5, 10 and
   15 minute targets select a short session, one open prompt or up to three
   open prompts. The targets are approximate, not timers.
5. Try the café, market and weekend choices in Russian, Lingala, Swahili,
   Moroccan Arabic, Simplified Chinese or either Spanish variety. Choose a
   different reply, request a repeat and compare the result. New text-only
   variants have no model audio until new recordings are available.
6. Choose English at **Niveau expert** and start the debate with Marcus.
   His opening statement should invite you to express polite doubt. Tap
   **Indice** for a sentence starter, then **Voir un exemple** if needed.
   Type “I see your point, but I’m not entirely convinced” and check that you
   are prompted to give your own opinion. Equivalent replies count as
   practice and do not earn a pronunciation score.
7. Open `/new-v` in the same browser and check the same learner is present.
   Open `/classic` to check that its original path and language are unchanged.

Checked first-try answers without revealed help count towards independent
use. Repeated independent use of an intent in different settings hides
translations. Difficult lines restore help and can be replayed from Home.
Quiet choices, self-checks and open prompts are separate from verified speech.
These milestones are practice activities and do not certify a CEFR level.

## What an episode earns

Finishing the basics or an episode puts each phrase the learner answered
into spaced review, unless it already has a schedule. A phrase said alone
and understood by the speech check, or written without the model in view,
starts as good. Anything else starts as hard and comes back sooner.
Improvised lines of an encounter and picture words get no review card.

The first finish of an episode earns 15 XP, the basics 5 XP and a replay
5 XP once a day, so the day counts for the streak. A run where every reply
was only read off the model earns no XP. A short episode never completes
its mission: **Missions terminées** counts the full dialogue only, and
**Progrès** shows **Épisodes joués** beside it. The phrase games and
**Rappel de mémoire** open from practised phrases, four being enough.
On the first start after this change, phrases already recorded as practised
receive their review cards once, without XP.

The last screen of an episode or of the basics says what it earned in one
line, such as **+15 XP · 2 phrases ajoutées à vos révisions**. The line is
absent when nothing was earned. Home shows the streak as a flame beside the
settings gear once there is one, and a **Réviser** card among the others
while phrases are due, with their number and the time a session takes.
Home looks again when the next phrase falls due and when the app returns
to the front, so both stay right on a screen left open.

## What each level practises

- **Je débute** introduces the illustrated words before a scene, practising
  both directions. When a new speaking turn introduces an unfamiliar
  expression, read the translation and check the meaning before speaking.
  Try lost luggage or enter a mission from a direct lesson link.
- **Je connais quelques mots** gives a short picture-to-word review, followed
  by a model and a shorter exchange. Returning to the beginner level still
  offers the full set of exercises.
- **Je peux discuter** goes straight into dialogue after the story opens.
  Each prompt gives the meaning. **Indice** offers the opening words when
  possible. Plan the whole weekend, including the time and activity.
- **Niveau expert** gives a communication goal. The microphone uses the
  existing speech service. The local matcher in `reply_match.dart` accepts
  alternative phrasings for selected turns, including all five turns with
  Marcus. It checks the whole reply, including negative words. A learner
  who writes a different paraphrase can compare it with the model and
  choose to continue ungraded. Typed answers stay on the device.

## Checks

Run `flutter analyze`, `flutter test` and the repository's web smoke test
against the Caddy image. The web smoke test needs the previous-content
fixture and local course files, as mounted by the web-image CI job.
`test/adventure_test.dart` covers priority tracks, audio compatibility,
placement, independent responses and an offline self-check.
`test/episode_credit_test.dart` covers what an episode earns.
`test/scene_words_test.dart` checks vocabulary coverage, the small-screen
flow and the Expert response prompts. When adding chapters, update the
course entries in `lib/features/adventure/word_bank.dart` and check font
coverage with `test/script_fonts_test.dart`.
