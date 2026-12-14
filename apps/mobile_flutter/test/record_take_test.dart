// Reads the content bundle from disk (dart:io): VM only.
@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/audio/take_recorder.dart';
import 'package:langquest_mobile/core/backend/pronunciation_report.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/services/speech_service.dart';
import 'package:langquest_mobile/core/platform/browser_kind.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/l10n/l10n.dart';

import 'recording_fakes.dart';
import 'call_fakes.dart';
import 'support.dart';

/// The device voice, without a synthesizer: every locale has a voice; stops are counted.
class FakeSpeech extends SpeechService {
  int stops = 0;

  @override
  Future<bool> supports(String? locale) async => locale != null;

  @override
  Future<void> speak(String text, {required String locale, bool slow = false}) async {}

  @override
  Future<void> stop() async => stops++;
}

class _BlockedPreview extends FakeTake {
  @override
  Future<void> play() async => throw const ReplayException();
}

class _SlowRecorder extends FakeRecorder {
  _SlowRecorder() : super(take: FakeTake());
  final opening = Completer<void>();
  final closing = Completer<void>();

  @override
  Future<void> start() async {
    await opening.future;
    if (!disposed) await super.start();
  }

  @override
  Future<RecordedTake?> stop() async {
    await closing.future;
    return super.stop();
  }
}

void main() {
  test('levels are dBFS of the peak sample; the silence floor is the server speech gate\'s', () {
    expect(peakToDbfs(1), 0);
    expect(peakToDbfs(0.5), closeTo(-6.02, 0.01));
    expect(peakToDbfs(0), minLevelDbfs);
    expect(peakToDbfs(1e-12), minLevelDbfs);
    expect(silencePeakDbfs, -50);
    expect(isSilentTake(-50), isTrue);
    expect(isSilentTake(-49.9), isFalse);
    expect(isSilentTake(null), isFalse, reason: 'an unmeasured take is not called silent');
  });

  group('RecordTake', () {
    late List<FakeRecorder> recorders;
    late List<FakeRecorder> made;
    late FakeSpeech speech;

    Future<void> pump(
      WidgetTester tester, {
      bool adventure = false,
      bool canRecord = true,
      String? voiceLocale = 'es-ES',
      String device = 'en',
      SpeechChecker? checker,
      SpeechTarget? check,
      ValueChanged<SpeechVerdict>? onVerdict,
      BrowserKind browser = BrowserKind.other,
      PronunciationReporter? reporter,
      TakeReport report = TakeReport.mission,
      bool clips = true,
    }) async {
      made = [];
      speech = FakeSpeech();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...await testOverrides(device: device, adventure: adventure),
            speechServiceProvider.overrideWithValue(speech),
            // The reference voice: the course's recorded clips (the device's voice is never used).
            clipPlayerFactoryProvider.overrideWithValue(clips ? () => FakeClipPlayer(instant: true) : null),
            speechCheckerProvider.overrideWithValue(checker),
            browserKindProvider.overrideWithValue(browser),
            pronunciationReporterProvider.overrideWithValue(reporter),
            takeRecorderFactoryProvider.overrideWithValue(
              canRecord
                  ? () {
                      final recorder = recorders.removeAt(0);
                      made.add(recorder);
                      return recorder;
                    }
                  : null,
            ),
          ],
          child: MaterialApp(
            locale: Locale(device),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Center(
                child: RecordTake(voiceLocale: voiceLocale, centered: true, check: check, onVerdict: onVerdict, report: report),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> tap(WidgetTester tester, String label) async {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('red tracks capture only, including slow startup, cancelled hold and delayed file creation', (tester) async {
      final cancelled = _SlowRecorder();
      final live = _SlowRecorder();
      recorders = [cancelled, live];
      await pump(tester, adventure: true);
      final mic = find.byKey(const ValueKey('round-microphone'));
      bool red() {
        final decoration = tester.widget<Container>(mic).decoration! as BoxDecoration;
        return decoration.gradient!.colors.first == const Color(0xffff8293);
      }

      final first = await tester.startGesture(tester.getCenter(mic));
      await tester.pump(const Duration(seconds: 2));
      expect(red(), isFalse);
      expect(find.text('Opening microphone…'), findsOneWidget);
      await first.up();
      await tester.pump();
      cancelled.opening.complete();
      await tester.pump();
      expect(cancelled.disposed, isTrue);
      expect(find.textContaining('Too short.'), findsOneWidget);
      expect(find.text('Restart'), findsNothing);
      final second = await tester.startGesture(tester.getCenter(mic));
      await tester.pump(const Duration(seconds: 2));
      expect(red(), isFalse);
      live.opening.complete();
      await tester.pump();
      await tester.pump();
      expect(red(), isTrue);
      await second.up();
      await tester.pump();
      expect(red(), isFalse);
      expect(find.text('Finishing recording…'), findsOneWidget);
      live.closing.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Restart'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('each short word starts on down and is sent once on release, even after a slow start', (tester) async {
      const target = SpeechTarget(expressionId: 'beginner/russian-tea-word', excerpt: 'Чай');
      const ok = SpeechVerdict(SpeechVerdictKind.understood);
      final checker = FakeChecker([ok, ok]);
      final word = FakeTake(duration: const Duration(milliseconds: 305));
      final again = FakeTake(duration: const Duration(milliseconds: 240));
      recorders = [FakeRecorder(take: word), FakeRecorder(take: again)];
      await pump(tester, adventure: true, checker: checker, check: target);
      for (final take in [word, again]) {
        final mic = find.byKey(const ValueKey('round-microphone'));
        final pointer = await tester.startGesture(tester.getCenter(mic));
        expect(made.last.started, isTrue);
        await tester.pump();
        await tester.pump(Duration(milliseconds: take == word ? 480 : 550));
        await pointer.up();
        await tester.pump();
        await tester.pump();
        expect(checker.checked.last, (take, target));
        await tester.tap(find.text('Restart'));
        await tester.pump();
      }
      expect(checker.checked, hasLength(2));
    });

    testWidgets('a failed speech request can resend the same clip without double-sending or reopening the mic', (tester) async {
      const target = SpeechTarget(expressionId: 'ch:m:hola');
      final checker = FakeChecker([null, const SpeechVerdict(SpeechVerdictKind.understood)]);
      final take = FakeTake();
      recorders = [FakeRecorder(take: take)];
      await pump(tester, adventure: true, checker: checker, check: target);
      final hold = await tester.startGesture(tester.getCenter(find.text('Hold to speak')));
      await tester.pump(const Duration(seconds: 1));
      await hold.up();
      await tester.pump();
      await tester.pump();
      expect(checker.checked, [(take, target)]);
      checker.gate = Completer<void>();
      await tester.tap(find.text('Resend'));
      await tester.tap(find.text('Resend'));
      await tester.pump();
      expect(find.text('Resend'), findsNothing);
      checker.gate!.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Understood!'), findsOneWidget);
      expect(checker.checked, [(take, target), (take, target)]);
      expect(made, hasLength(1));
    });

    testWidgets('a held take is checked exactly once on release, including retries', (tester) async {
      const target = SpeechTarget(expressionId: 'ch:m:hola', chapterKey: 'ch', missionKey: 'm');
      final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.notUnderstood), const SpeechVerdict(SpeechVerdictKind.understood)]);
      final first = FakeTake();
      final second = FakeTake();
      recorders = [FakeRecorder(take: first), FakeRecorder(take: second)];
      await pump(tester, adventure: true, checker: checker, check: target);
      Future<void> hold() async {
        final sent = checker.checked.length;
        final pointer = await tester.startGesture(tester.getCenter(find.text('Hold to speak')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Release to send'), findsOneWidget);
        expect(made.last.stopped, isFalse);
        expect(checker.checked, hasLength(sent));
        await pointer.up();
        await tester.pump();
        await tester.pump();
        expect(made.last.stopped, isTrue);
        expect(find.text('Send'), findsNothing);
        expect(checker.checked, hasLength(sent + 1));
      }

      await hold();
      await tester.tap(find.text('Restart'));
      await tester.pump();
      expect(first.disposed, isTrue);
      await hold();
      expect(checker.checked, [(first, target), (second, target)]);
    });

    testWidgets('a failed replay after release allows a restart without resubmitting', (tester) async {
      final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.notUnderstood)]);
      final take = _BlockedPreview();
      recorders = [FakeRecorder(take: take)];
      await pump(
        tester,
        adventure: true,
        checker: checker,
        check: const SpeechTarget(expressionId: 'ch:m:hola'),
      );
      final hold = await tester.startGesture(tester.getCenter(find.text('Hold to speak')));
      await tester.pump(const Duration(seconds: 1));
      await hold.up();
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byTooltip('Play your recording'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.textContaining('Couldn’t play your recording'), findsOneWidget);
      expect(find.byTooltip('Play your recording'), findsOneWidget);
      await tester.tap(find.text('Restart'));
      await tester.pump();
      expect(take.disposed, isTrue);
      expect(checker.checked.single.$1, take);
    });

    testWidgets('a timer stopping a forgotten hold does not send it', (tester) async {
      final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.understood)]);
      final take = FakeTake();
      recorders = [FakeRecorder(take: take)];
      await pump(tester, adventure: true, checker: checker, check: const SpeechTarget(expressionId: 'ch:m:hola'));
      final pointer = await tester.startGesture(tester.getCenter(find.text('Hold to speak')));
      await tester.pump();
      await tester.pump(RecordTake.maxTake);
      await tester.pump();
      await pointer.up();
      await tester.pump();
      expect(made.single.stopped, isTrue);
      expect(checker.checked, isEmpty);
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(checker.checked.single.$1, take);
    });

    testWidgets('taps, cancelled holds, short clips and silence never reach the checker', (tester) async {
      final checker = FakeChecker([]);
      recorders = [
        FakeRecorder(take: FakeTake()),
        FakeRecorder(take: FakeTake()),
        FakeRecorder(take: FakeTake(duration: const Duration(milliseconds: 200))),
        FakeRecorder(take: FakeTake(peakLevelDb: -65)),
      ];
      await pump(tester, adventure: true, checker: checker, check: const SpeechTarget(expressionId: 'ch:m:hola'));
      final mic = find.byKey(const ValueKey('round-microphone'));
      await tester.tap(mic);
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        final hold = await tester.startGesture(tester.getCenter(mic));
        await tester.pump(const Duration(seconds: 1));
        if (i == 0) {
          await hold.cancel();
        } else {
          await hold.up();
        }
        await tester.pump();
        await tester.pump();
        if (i == 1) expect(find.textContaining('Too short.'), findsOneWidget);
      }
      expect(made, hasLength(4));
      expect(made.every((r) => r.disposed), isTrue);
      expect(checker.checked, isEmpty);
    });

    testWidgets('a brief press that captured audible audio shows a hold hint and never sends', (tester) async {
      final checker = FakeChecker([]);
      recorders = [FakeRecorder(take: FakeTake(duration: const Duration(milliseconds: 320)))];
      await pump(tester, adventure: true, checker: checker, check: const SpeechTarget(expressionId: 'ch:m:hola'));
      final hold = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('round-microphone'))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 375));
      expect(find.text('Release to send'), findsOneWidget);
      await hold.up();
      await tester.pump();
      expect(find.textContaining('press and hold the mic'), findsOneWidget);
      expect(checker.checked, isEmpty);
      expect(made.single.disposed, isTrue);
      await tester.pump(const Duration(seconds: 4));
    });

    testWidgets('a quick tap gives a transient hold hint and never submits a take', (tester) async {
      recorders = [FakeRecorder(take: FakeTake()), FakeRecorder(take: FakeTake()), FakeRecorder(take: FakeTake())];
      await pump(tester, adventure: true);
      final mic = find.byKey(const ValueKey('round-microphone'));
      final tip = find.textContaining('press and hold the mic');
      await tester.tap(mic);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(tip, findsOneWidget);
      expect(made.single.disposed, isTrue);
      expect(find.text('Confirm'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      expect(tip, findsNothing);
      await tester.tap(mic);
      await tester.pump();
      final hold = await tester.startGesture(tester.getCenter(mic));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(tip, findsNothing);
      expect(find.text('Release to confirm'), findsOneWidget);
      await hold.up();
      await tester.pump();
      await tester.pump();
      expect(find.text('Confirm'), findsNothing);
      expect(find.byTooltip('Play your recording'), findsOneWidget);
    });

    testWidgets('a cancelled hold explains the interruption and a fresh press can send immediately', (tester) async {
      const target = SpeechTarget(expressionId: 'ch:m:hola');
      final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.understood)]);
      final next = FakeTake();
      recorders = [FakeRecorder(take: FakeTake()), FakeRecorder(take: next)];
      await pump(tester, adventure: true, checker: checker, check: target);
      final pointer = await tester.startGesture(tester.getCenter(find.text('Hold to speak')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await pointer.cancel();
      await tester.pump();
      expect(made.single.disposed, isTrue);
      expect(checker.checked, isEmpty);
      expect(find.text('Hold to speak'), findsOneWidget);
      expect(find.text('Recording interrupted. Nothing was sent.'), findsOneWidget);
      expect(find.text('Send'), findsNothing);
      final retry = await tester.startGesture(tester.getCenter(find.text('Hold to speak')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Recording interrupted'), findsNothing);
      await retry.up();
      await tester.pump();
      await tester.pump();
      expect(checker.checked, [(next, target)]);
    });

    testWidgets('backgrounding during permission cannot send or erase the explanation on return', (tester) async {
      final slow = _SlowRecorder();
      final checker = FakeChecker([]);
      recorders = [slow];
      await pump(tester, adventure: true, checker: checker, check: const SpeechTarget(expressionId: 'ch:m:hola'));
      final hold = await tester.startGesture(tester.getCenter(find.text('Hold to speak')));
      await tester.pump(const Duration(milliseconds: 500));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      slow.opening.complete();
      await hold.up();
      await tester.pump();
      await tester.pump();
      expect(slow.disposed, isTrue);
      expect(checker.checked, isEmpty);
      expect(find.text('Recording interrupted. Nothing was sent.'), findsOneWidget);
    });

    testWidgets('is not shown where the device cannot record (visible means usable)', (tester) async {
      recorders = [];
      await pump(tester, canRecord: false);
      expect(find.text('Record yourself'), findsNothing);
      expect(find.text('Your recording stays on this device.'), findsNothing);
    });

    testWidgets('record, stop, then hear the take next to the reference — no score anywhere', (tester) async {
      final take = FakeTake();
      recorders = [FakeRecorder(take: take)];
      await pump(tester);
      expect(find.text('Record yourself'), findsOneWidget);
      expect(find.text('Your recording stays on this device.'), findsOneWidget);

      await tap(tester, 'Record yourself');
      expect(made.single.started, isTrue);
      expect(speech.stops, 1, reason: 'the reference voice is stopped so it does not end up in the take');
      expect(find.bySemanticsLabel('Stop recording'), findsOneWidget);
      made.single.level(-20);
      await tester.pump(const Duration(milliseconds: 1200));
      expect(find.text('0:01'), findsOneWidget);

      await tap(tester, 'Stop recording');
      expect(made.single.stopped, isTrue);
      expect(made.single.disposed, isTrue, reason: 'the microphone is released as soon as the take is made');
      expect(find.text('My voice'), findsOneWidget);
      expect(find.text('Again'), findsOneWidget);
      expect(find.text('Compare: Listen, then My voice.'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);

      await tap(tester, 'Play your recording');
      expect(take.plays, 1);
      expect(find.bySemanticsLabel('Stop playing your recording'), findsOneWidget);
      take.stop();
      await tester.pump();
      expect(find.text('My voice'), findsOneWidget);
    });

    testWidgets('recording again drops the previous take', (tester) async {
      final first = FakeTake();
      recorders = [FakeRecorder(take: first), FakeRecorder(take: FakeTake())];
      await pump(tester);
      await tap(tester, 'Record yourself');
      await tap(tester, 'Stop recording');
      await tap(tester, 'Record again');
      expect(first.disposed, isTrue);
      expect(made, hasLength(2));
      expect(made.last.started, isTrue);
    });

    testWidgets('a silent take is called what it is, and offers no playback', (tester) async {
      final silent = FakeTake(peakLevelDb: -63);
      recorders = [FakeRecorder(take: silent)];
      await pump(tester);
      await tap(tester, 'Record yourself');
      await tap(tester, 'Stop recording');
      expect(find.text('I didn’t hear anything. Check your microphone and try again.'), findsOneWidget);
      expect(find.text('My voice'), findsNothing);
      expect(silent.disposed, isTrue);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('a slip of the finger (under half a second) is not a take', (tester) async {
      final slip = FakeTake(duration: const Duration(milliseconds: 200));
      recorders = [FakeRecorder(take: slip)];
      await pump(tester);
      await tap(tester, 'Record yourself');
      await tap(tester, 'Stop recording');
      expect(slip.disposed, isTrue);
      expect(find.text('Record yourself'), findsOneWidget);
    });

    testWidgets('a blocked microphone is explained, and can be tried again', (tester) async {
      recorders = [FakeRecorder(failure: RecorderFailure.blocked), FakeRecorder(take: FakeTake())];
      await pump(tester);
      await tap(tester, 'Record yourself');
      expect(find.text('The microphone is blocked. Allow it for this site, then try again.'), findsOneWidget);
      expect(made.first.disposed, isTrue);
      await tap(tester, 'Try again');
      expect(made.last.started, isTrue);
      expect(find.bySemanticsLabel('Stop recording'), findsOneWidget);
    });

    testWidgets('a blocked microphone: the steps to allow it, for this device', (tester) async {
      for (final (browser, steps, others) in [
        (BrowserKind.iosApp, 'Privacy & Security › Microphone', 'Website Settings'),
        (BrowserKind.androidApp, 'Apps › LangQuest › Permissions', 'Website Settings'),
        (BrowserKind.iosSafari, 'Website Settings › Microphone › Allow', 'Permissions › Microphone'),
        (BrowserKind.android, 'Permissions › Microphone › Allow', 'Website Settings'),
        (BrowserKind.desktop, 'set Microphone to Allow', 'Website Settings'),
      ]) {
        recorders = [FakeRecorder(failure: RecorderFailure.blocked)];
        await pump(tester, browser: browser);
        await tap(tester, 'Record yourself');
        expect(find.text('How to allow the microphone'), findsOneWidget);
        expect(find.textContaining(steps), findsNothing, reason: 'closed until asked');
        await tester.tap(find.text('How to allow the microphone'));
        await tester.pump();
        expect(find.textContaining(steps), findsOneWidget, reason: '$browser');
        expect(find.textContaining(others), findsNothing, reason: 'only this device\'s steps');
        await tester.pumpWidget(const SizedBox());
      }
    });

    group('kept for the pronunciation report', () {
      const target = SpeechTarget(expressionId: 'ch:m:hola', chapterKey: 'ch', missionKey: 'm');
      const understood = SpeechVerdict(SpeechVerdictKind.understood, heard: 'Hola');

      Map<String, Map<String, KeptTake>> kept(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(RecordTake))).read(missionTakesProvider);

      Future<void> say(WidgetTester tester) async {
        await tap(tester, 'Record yourself');
        await tap(tester, 'Stop recording');
        await tester.pumpAndSettle();
      }

      testWidgets('a checked take with speech is kept for its mission\'s report: no AI listens to it on its own', (tester) async {
        final semantics = tester.ensureSemantics();
        recorders = [FakeRecorder(take: FakeTake(peakLevelDb: -12)), FakeRecorder(take: FakeTake(peakLevelDb: -8))];
        final reporter = FakeReporter([]);
        await pump(tester, checker: FakeChecker([understood, understood]), check: target, reporter: reporter);
        await say(tester);
        final first = kept(tester)['m']!['ch:m:hola']!;
        expect((first.phraseId, first.referenceId, first.peakLevelDb), ('ch:m:hola', 'ch:m:hola', -12.0));
        expect(first.wav, isNotEmpty, reason: 'the WAV a listening model hears');
        expect(find.textContaining('AI'), findsNothing, reason: 'nothing about pronunciation until the mission ends');
        // Another take of the same phrase replaces it.
        await tap(tester, 'Record again');
        await tap(tester, 'Stop recording');
        await tester.pumpAndSettle();
        expect(kept(tester)['m']!.values.single.peakLevelDb, -8.0);
        expect(reporter.calls, isEmpty, reason: 'one report at the end of the mission, no model call per take');
        semantics.dispose();
      });

      testWidgets('a focused redo keeps its takes apart; review takes, a take the server heard nothing in, or no report, are not kept', (tester) async {
        final semantics = tester.ensureSemantics();
        recorders = [FakeRecorder(take: FakeTake())];
        await pump(tester, checker: FakeChecker([understood]), check: target, reporter: FakeReporter([]), report: TakeReport.redo);
        await say(tester);
        expect(kept(tester).keys, ['m#redo']);
        await tester.pumpWidget(const SizedBox());

        recorders = [FakeRecorder(take: FakeTake())];
        await pump(tester, checker: FakeChecker([understood]), check: target, reporter: FakeReporter([]), report: TakeReport.none);
        await say(tester);
        expect(kept(tester), isEmpty);
        await tester.pumpWidget(const SizedBox());

        recorders = [FakeRecorder(take: FakeTake())];
        await pump(tester, checker: FakeChecker([const SpeechVerdict(SpeechVerdictKind.noSpeech)]), check: target, reporter: FakeReporter([]));
        await say(tester);
        expect(kept(tester), isEmpty);
        await tester.pumpWidget(const SizedBox());

        // Signed out (no report can be made): only the meaning is checked.
        recorders = [FakeRecorder(take: FakeTake())];
        await pump(tester, checker: FakeChecker([understood]), check: target);
        await say(tester);
        expect(find.text('Understood!'), findsOneWidget);
        expect(kept(tester), isEmpty);
        semantics.dispose();
      });
    });

    testWidgets('a forgotten recording stops by itself', (tester) async {
      recorders = [FakeRecorder(take: FakeTake(duration: RecordTake.maxTake))];
      await pump(tester);
      await tap(tester, 'Record yourself');
      await tester.pump(RecordTake.maxTake);
      await tester.pump();
      expect(made.single.stopped, isTrue);
      expect(find.text('My voice'), findsOneWidget);
    });

    testWidgets('leaving the line while recording releases the microphone', (tester) async {
      recorders = [FakeRecorder(take: FakeTake())];
      await pump(tester);
      await tap(tester, 'Record yourself');
      await tester.pumpWidget(const SizedBox());
      expect(made.single.disposed, isTrue);
    });

    testWidgets('without a reference voice there is nothing to name in the comparison hint', (tester) async {
      recorders = [FakeRecorder(take: FakeTake())];
      await pump(tester, voiceLocale: null, clips: false);
      await tap(tester, 'Record yourself');
      await tap(tester, 'Stop recording');
      expect(find.text('My voice'), findsOneWidget);
      expect(find.textContaining('Compare'), findsNothing);
    });

    testWidgets('in French', (tester) async {
      recorders = [FakeRecorder(take: FakeTake())];
      await pump(tester, device: 'fr');
      expect(find.text('Enregistrez-vous'), findsOneWidget);
      await tap(tester, 'Enregistrez-vous');
      await tap(tester, 'Arrêter l’enregistrement');
      expect(find.text('Comparez : Écouter, puis Ma voix.'), findsOneWidget);
    });

    group('checked by the server', () {
      const target = SpeechTarget(
        expressionId: 'es_es_ch1_arrival_madrid:es_greet_and_introduce:hola',
        chapterKey: 'es_es_ch1_arrival_madrid',
        missionKey: 'es_greet_and_introduce',
      );

      testWidgets('a take is checked: understood, with what was heard, and the verdict is reported', (tester) async {
        final take = FakeTake();
        final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.understood, heard: 'hola buenos días')])..gate = Completer<void>();
        final verdicts = <SpeechVerdict>[];
        recorders = [FakeRecorder(take: take)];
        await pump(tester, checker: checker, check: target, onVerdict: verdicts.add);
        expect(find.text('LangQuest checks what you said; the recording isn’t kept.'), findsOneWidget);
        expect(find.text('Your recording stays on this device.'), findsNothing);

        await tap(tester, 'Record yourself');
        await tap(tester, 'Stop recording');
        expect(find.text('Checking what you said…'), findsOneWidget);
        expect(checker.checked.single.$1, same(take));
        expect(checker.checked.single.$2.expressionId, target.expressionId);
        expect(find.textContaining('Compare'), findsNothing, reason: 'the verdict replaces the comparison hint');

        checker.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.text('Understood!'), findsOneWidget);
        expect(find.text('I heard: “hola buenos días”'), findsOneWidget);
        expect(verdicts.single.understood, isTrue);
        expect(find.text('My voice'), findsOneWidget, reason: 'the take can still be played back');
        expect(find.textContaining('%'), findsNothing, reason: 'meaning, never a score');
      });

      testWidgets('not quite: what was heard, a hint, and another try is checked again', (tester) async {
        final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'ola'), const SpeechVerdict(SpeechVerdictKind.understood, heard: 'hola')]);
        recorders = [FakeRecorder(take: FakeTake()), FakeRecorder(take: FakeTake())];
        await pump(tester, checker: checker, check: target);
        await tap(tester, 'Record yourself');
        await tap(tester, 'Stop recording');
        await tester.pumpAndSettle();
        expect(find.text('Not quite'), findsOneWidget);
        expect(find.text('I heard: “ola”'), findsOneWidget);
        expect(find.text('Listen to the model, then try again.'), findsOneWidget);

        await tap(tester, 'Record again');
        expect(find.text('Not quite'), findsNothing, reason: 'a new take clears the old verdict');
        await tap(tester, 'Stop recording');
        await tester.pumpAndSettle();
        expect(find.text('Understood!'), findsOneWidget);
        expect(checker.checked, hasLength(2));
      });

      testWidgets('the server heard no speech: said like a silent take, no playback', (tester) async {
        final take = FakeTake();
        recorders = [FakeRecorder(take: take)];
        await pump(tester, checker: FakeChecker([const SpeechVerdict(SpeechVerdictKind.noSpeech)]), check: target);
        await tap(tester, 'Record yourself');
        await tap(tester, 'Stop recording');
        await tester.pump();
        expect(find.text('I didn’t hear anything. Check your microphone and try again.'), findsOneWidget);
        expect(find.text('My voice'), findsNothing);
        expect(take.disposed, isTrue);
      });

      testWidgets('a check that fails falls back to comparing by ear', (tester) async {
        recorders = [FakeRecorder(take: FakeTake())];
        await pump(tester, checker: FakeChecker([null]), check: target);
        await tap(tester, 'Record yourself');
        await tap(tester, 'Stop recording');
        await tester.pump();
        expect(find.text('Couldn’t check this take. Compare: Listen, then My voice.'), findsOneWidget);
        expect(find.text('Understood!'), findsNothing);
      });

      testWidgets('a silent take is never sent; a line without a target is never checked', (tester) async {
        final checker = FakeChecker([]);
        recorders = [FakeRecorder(take: FakeTake(peakLevelDb: -70)), FakeRecorder(take: FakeTake())];
        await pump(tester, checker: checker, check: target);
        await tap(tester, 'Record yourself');
        await tap(tester, 'Stop recording');
        expect(checker.checked, isEmpty);
        await tester.pumpWidget(const SizedBox());

        recorders = [FakeRecorder(take: FakeTake())];
        await pump(tester, checker: checker);
        expect(find.text('Your recording stays on this device.'), findsOneWidget);
        await tap(tester, 'Record yourself');
        await tap(tester, 'Stop recording');
        expect(checker.checked, isEmpty);
        expect(find.text('Compare: Listen, then My voice.'), findsOneWidget);
      });

      testWidgets('an account that keeps recordings says so', (tester) async {
        recorders = [];
        await pump(tester, checker: FakeChecker([], keepsRecordings: true), check: target);
        expect(find.text('LangQuest checks what you said; recordings are kept as your privacy settings allow.'), findsOneWidget);
      });

      testWidgets('in French', (tester) async {
        recorders = [FakeRecorder(take: FakeTake())];
        await pump(
          tester,
          device: 'fr',
          checker: FakeChecker([const SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'ola')]),
          check: target,
        );
        await tap(tester, 'Enregistrez-vous');
        await tap(tester, 'Arrêter l’enregistrement');
        await tester.pumpAndSettle();
        expect(find.text('Pas tout à fait'), findsOneWidget);
        expect(find.text('J’ai entendu : « ola »'), findsOneWidget);
      });
    });
  });
}
