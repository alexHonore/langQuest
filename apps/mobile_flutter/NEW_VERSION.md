# Comparing learner editions

The same Flutter release serves both editions. The default route `/#/` uses
the classic flow. Caddy redirects `/new-v` and `/new-v/` to `/#/new-v/`.
The hash prefix selects the edition before the Flutter binding starts.
Pasting a different edition into the current tab reloads the app scope.

## What is shared

The backend, account session, course enrollments needed for speech checks,
content cache and corrected audio files are shared. The comparison edition
uses separate browser storage for learner progress, activity, calls, reports,
placement and review. It does not restore or upload mission completions.
It can create a server enrollment for a new course. The existing speech and
recording retention settings apply to explicitly submitted speech checks.

## Testing in French

1. Start Russian on the comparison route. Check that the Latin reading leads,
   with Cyrillic below it. Pick a beginner level and the everyday goal.
2. Enter the first scene. Match the greetings to pictures, then choose the
   words from pictures. Miss one and check that it returns once. Finish
   the set to unlock speaking. At the café, practise the drink and the
   polite request separately before trying the full order. **Passer** skips
   word practice for this visit only. Reopening a completed set goes
   straight to the lesson.
3. Hold the microphone, release, play back and restart. Only **Envoyer** submits
   to a checker. **Valider** confirms a local practice take. The user can switch
   to quiet practice and restore the microphone from the next speaking turn.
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
7. Switch back to the classic URL. The original local path and language
   should be unchanged. Repeat with both URLs open in separate tabs.

Checked first-try answers without revealed help count towards independent
use. Repeated independent use of an intent in different settings hides
translations. Difficult lines restore help and can be replayed from Home.
Quiet choices, self-checks and open prompts are separate from verified speech.
These milestones are practice activities and do not certify a CEFR level.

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
`test/scene_words_test.dart` checks vocabulary coverage, the small-screen
flow and the Expert response prompts. When adding chapters, update the
course entries in `lib/features/adventure/word_bank.dart` and check font
coverage with `test/script_fonts_test.dart`.
