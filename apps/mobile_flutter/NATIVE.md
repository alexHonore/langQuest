# LangQuest for iOS and Android

Both mobile targets start the same Adventure edition as the web root (`/`).
They use the same Flutter widget tree, routes, lesson logic, artwork, fonts,
animations, theme and accessibility settings. The app fills a phone and uses
the web app's centered frame on a tablet. The operating system controls the
initial launch surface, safe areas, keyboard, permission prompts, file picker
and installed text-to-speech voices.

Each installation has its own learner state. As on the web, Adventure keeps
progress and history locally. Signing in does not import browser progress or
Classic mission completions. First launch needs access to the public catalog.
Opened courses and previously heard public clips can be reused offline while
cached. Microphone takes and synthesized replies stay out of that cache.

## Build without deploying

From `apps/mobile_flutter`, use Flutter 3.47.7 and Dart 3.13.5. Android needs
JDK 17 or later, Android SDK 36 and NDK 28.2.13676358. The minimum Android API
is 24. iOS needs macOS, Xcode, an installed simulator runtime and CocoaPods
for the remaining non-SwiftPM plugin. The deployment target is iOS 15.
Linux host tests need Clang for the audio decoder.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
# On a Mac
flutter build ios --debug --simulator --no-pub
```

The manual [Flutter mobile build checks](../../.github/workflows/flutter-native.yml)
workflow compiles those debug targets. It has no automatic triggers, signing
credentials, artifact uploads or distribution steps. It never installs an app.
The existing identifiers are `org.langquest.langquestMobile` on iOS and
`org.langquest.langquest_mobile` on Android. Confirm ownership and store
identifiers before setting up any future distribution signing.

## Match a configured web instance

Plain debug builds use the public catalog with local learning. For the tester
passcode, accounts, server speech checks and calls, use the **same public client
configuration** as the web instance. Its server supplies these values in
`/config.json`. With curl and jq, copy only the four public fields into the
ignored file below. Use a trusted instance and check that its URLs are absolute
HTTPS URLs. A blank content URL selects the usual public bucket.

```sh
curl -fsS https://web-languest.tayoo.app/config.json | jq -e '{
  LQ_SUPABASE_URL: .supabaseUrl,
  LQ_SUPABASE_ANON_KEY: .supabaseAnonKey,
  LQ_API_BASE_URL: .apiBaseUrl,
  LQ_CONTENT_BASE_URL: (.contentBaseUrl // "")
}' > native.local.json

flutter build apk --debug --dart-define-from-file=native.local.json
# On a Mac
flutter build ios --debug --simulator --dart-define-from-file=native.local.json
```

These values ship in the binary. Use only a publishable or anonymous Supabase
key. Never put service credentials, passwords, tester codes or signing keys in
the file. For email confirmation and password reset, the auth provider must
allow `org.langquest.mobile://auth/callback`. The app handles one-time codes on
cold and warm starts. Configuring a provider is separate from building the app.

## Device checks

When device testing is authorized, use a dedicated emulator, simulator or test
phone. The following command installs a **test** build on the selected device.
It checks the splash, French onboarding, slowed MP3 playback and two WAV replays
without using the microphone or a server account.

```sh
flutter test integration_test/mobile_test.dart -d DEVICE_ID
```

Before distribution, compare the same course and settings side by side with
the web root at equal viewport size and text scale. Follow the
[French lesson walkthrough](NEW_VERSION.md#testing-in-french) on both platforms.

- Check the passcode on a configured build, course selection, Melo's animation,
  the opening story, lesson transitions, feedback, games and rewards. Repeat
  with both themes, reduced motion, enlarged text and a tablet keyboard.
- Listen normally and slowly. Check subtitle timing, lip movement, interface
  sounds, ambience fading under speech and silence while recording. Background
  and resume the app during both recording and playback.
- On physical devices, allow and deny microphone access. Hold for a short word,
  cancel, try silence, replay twice and retry a failed check. Check a live call
  and a speech assessment with an authorized test account and course.
- Test both email links with the app closed and open. Save and cancel a JSON
  export. Relaunch offline with a previously opened course and check progress.

The widget tests compare two rendered welcome frames under iOS and Android
settings. They use one Flutter test renderer. Hardware rendering, audio routing
and operating-system behavior still require device checks.
