@TestOn('vm')
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/backend/pronunciation_coach.dart';
import 'package:langquest_mobile/core/backend/pronunciation_report.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/core/services/lesson_speech.dart';
import 'package:langquest_mobile/core/services/speaking_stats.dart';
import 'package:langquest_mobile/features/adventure/story_widgets.dart';
import 'package:langquest_mobile/features/adventure/turn_layout.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'call_fakes.dart' show FakeClipPlayer;
import 'recording_fakes.dart';
import 'support.dart';

const _ok = SpeechVerdict(SpeechVerdictKind.understood);
const _cafe = 'russian_cafe_order_drink';

class _SlowTake extends FakeTake {
  final gate = Completer<void>();
  @override
  Future<Uint8List?> wav({int sampleRate = 16000}) async {
    await gate.future;
    return super.wav(sampleRate: sampleRate);
  }
}

PronunciationReport _feedback(String mission, List<KeptTake> takes, bool redo) => PronunciationReport(
  missionKey: mission,
  lines: [
    for (final t in takes)
      ReportLine(
        phraseId: t.phraseId,
        feedback: const PronunciationFeedback(score: 72, band: PronunciationBand.clearAccent, matchesTarget: true, tip: 'Ouvrez le o.'),
      ),
  ],
  score: 72,
  band: PronunciationBand.clearAccent,
  summary: 'Ensemble intelligible.',
  strengths: const ['Rythme régulier.'],
  focus: [
    ReportFocus(title: 'La voyelle', tip: 'Écoutez la première syllabe.', phraseIds: [takes.first.phraseId]),
  ],
  at: testNow,
);

Future<void> frames(WidgetTester t) async {
  for (int i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tap(WidgetTester t, String label) async {
  final item = find.text(label).last;
  expect(item, findsOneWidget, reason: label);
  await t.ensureVisible(item);
  await t.tap(item);
  await frames(t);
}

Future<void> say(WidgetTester t) async {
  final mic = find.byKey(const ValueKey('round-microphone')).last;
  await t.ensureVisible(mic);
  final gesture = await t.startGesture(t.getCenter(mic));
  await frames(t);
  await gesture.up();
  await frames(t);
  expect(find.text('Envoyer'), findsNothing);
}

/// After a take that was not understood nothing has to be pressed to try again: the round button has stayed where
/// it was, between the two other ways to answer.
void canRetry(WidgetTester t) {
  expect(find.text('Refaire'), findsNothing);
  expect(find.byKey(const ValueKey('round-microphone')).hitTestable(), findsOneWidget);
  expect(find.byType(StorySideButton).hitTestable(), findsNWidgets(2));
}

Future<ProviderContainer> launch(
  WidgetTester t,
  String path,
  SpeechChecker? checker,
  FakeReporter reporter, {
  FakeTake Function()? take,
  bool expert = false,
}) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...await testOverrides(adventure: true),
        speechCheckerProvider.overrideWithValue(checker),
        pronunciationReporterProvider.overrideWithValue(reporter),
        takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: take?.call() ?? FakeTake())),
        clipPlayerFactoryProvider.overrideWithValue(() => FakeClipPlayer(instant: true)),
      ],
      child: const LangQuestApp(),
    ),
  );
  final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
  c.read(appStateProvider.notifier)
    ..setReduceMotion(true)
    ..enroll('russian', 'fr')
    ..setJourney(Journey(level: expert ? StartingLevel.expert : StartingLevel.beginner, goal: Goal.everyday));
  c.read(appRouterProvider).go(path);
  await frames(t);
  if (path.startsWith('/episode/')) {
    await tap(t, 'Entrer dans la scène');
    if (!expert) await tap(t, 'Passer');
  }
  return c;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> fullCafe(WidgetTester t, ProviderContainer c) async {
    final path = c.read(appStateProvider).learner.journey!;
    c.read(appStateProvider.notifier).setJourney(path.preferences(StartingLevel.expert, path.goal, 10));
    c.read(appRouterProvider).go('/episode/$_cafe?full=1&continued=1');
    await frames(t);
    for (int i = 0; i < 2; i++) {
      await say(t);
      await tap(t, 'Suivant');
    }
  }

  testWidgets('checked practice waits for a completed dialogue before creating one mission review', (t) async {
    final checker = FakeChecker([_ok, const SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'Чай'), _ok, _ok, _ok]);
    final reporter = FakeReporter([_feedback]);
    final c = await launch(t, '/episode/$_cafe?basics=1', checker, reporter);
    await say(t);
    expect(checker.checked.single.$2.expressionId, contains('russian_ch1:'));
    expect(find.text('Compris !'), findsOneWidget);
    await tap(t, 'Suivant');
    await say(t);
    expect(find.text('Pas tout à fait'), findsOneWidget);
    expect(find.textContaining('« Чай »'), findsOneWidget);
    expect(find.byKey(const ValueKey('story-forward')), findsNothing);
    // The way past a line that was not understood is the quiet "skip", not a purple button.
    expect(find.text('Passer'), findsOneWidget);
    expect(find.byTooltip('Continuer sans validation'), findsOneWidget);
    expect(reporter.calls, isEmpty);
    canRetry(t);
    await say(t);
    expect(checker.checked.last.$2.excerpt, 'Спасибо!');
    await tap(t, 'Suivant');
    await tap(t, 'Bonjour !');
    expect(find.text('Voir mon bilan'), findsNothing);
    expect(reporter.calls, isEmpty);
    expect(c.read(lessonHistoryProvider), isEmpty);
    await fullCafe(t, c);
    expect(reporter.calls.single.takes.map((take) => take.referenceId), contains(checker.checked.first.$2.expressionId));
    final review = c.read(lessonHistoryProvider).single;
    expect(review.understood, 4);
    expect(review.lines[1].retried, isTrue);
    expect(c.read(missionTakesProvider), isEmpty);
    await tap(t, 'Bilan de mission · 4/4');
    expect(find.text('Bilan de mission'), findsOneWidget);
    expect(find.text('Rythme régulier.'), findsOneWidget);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('La voyelle')), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Compris après un nouvel essai'),
      150,
      scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Compris après un nouvel essai'), findsOneWidget);
    await t.tap(find.byTooltip('Fermer').last);
    await frames(t);
    expect(c.read(learnerStoreProvider).readHistory(LessonHistory.key), isNot(contains('Чай')));
    c.invalidate(lessonHistoryProvider);
    c.invalidate(missionReportsProvider);
    c.read(appRouterProvider).go('/progress');
    await frames(t);
    await tap(t, 'Plus de détails');
    expect(find.text('Mes bilans oraux'), findsOneWidget);
    await tap(t, 'Commander au café');
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('La voyelle')), findsOneWidget);
    expect(reporter.calls, hasLength(1));
    expect(t.takeException(), isNull);
  });

  testWidgets('café reports the missing word, keeps corrections and never requests pronunciation against a longer phrase', (t) async {
    final checker = FakeChecker([_ok, const SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'Капучино'), _ok, _ok]);
    final reporter = FakeReporter([]);
    final c = await launch(t, '/episode/$_cafe', checker, reporter);
    await say(t);
    await tap(t, 'Suivant');
    await say(t);
    canRetry(t);
    await say(t);
    await tap(t, 'Suivant');
    await say(t);
    expect(checker.checked.last.$2.excerpt, 'Капучино, пожалуйста.');
    expect(reporter.calls, isEmpty);
    expect(c.read(speakingStatsProvider)['russian|fr']?.understood, 3);
    expect(c.read(appStateProvider).learner.journey!.independent, isEmpty);
    final turn = find.descendant(of: find.byType(TurnLayout), matching: find.byType(Scrollable)).first;
    expect(t.state<ScrollableState>(turn).position.maxScrollExtent, 0, reason: 'The result and its replay buttons fit above the next action.');
    expect(find.text('Voir mon bilan'), findsNothing);
    expect(find.textContaining('À suivre'), findsNothing);
    expect(find.text('Compris !'), findsOneWidget);
    expect(find.text('Continuer'), findsOneWidget);
    expect(find.bySemanticsLabel('Ensuite. Conversation avec Dima'), findsOneWidget);
    expect(c.read(lessonHistoryProvider), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('a full dialogue waits for the final WAV, keeps feedback visible and can retry a failed report', (t) async {
    final checker = FakeChecker([_ok, _ok]);
    final reporter = FakeReporter([(m, t, r) => null, _feedback]);
    final last = _SlowTake();
    int n = 0;
    final c = await launch(t, '/episode/$_cafe?full=1', checker, reporter, expert: true, take: () => n++ == 0 ? FakeTake() : last);
    await say(t);
    expect(find.text('Compris !'), findsOneWidget);
    await tap(t, 'Suivant');
    await say(t);
    expect(find.text('Suivant'), findsNothing);
    expect(reporter.calls, isEmpty);
    last.gate.complete();
    await frames(t);
    await tap(t, 'Suivant');
    expect(reporter.calls.single.takes, hasLength(2));
    expect(c.read(lessonHistoryProvider).single.mode, SpokenLesson.episode);
    await tap(t, 'Bilan de mission · 2/2');
    await tap(t, 'Réessayer');
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('La voyelle')), findsOneWidget);
    expect(reporter.calls, hasLength(2));
    expect(c.read(missionTakesProvider), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('a stalled report decoder cannot hide a successful speech check indefinitely', (t) async {
    final checker = FakeChecker([_ok]);
    final stalled = _SlowTake();
    await launch(t, '/episode/$_cafe?full=1', checker, FakeReporter([]), expert: true, take: () => stalled);
    await say(t);
    expect(checker.checked, hasLength(1));
    expect(find.text('Suivant'), findsNothing);
    await t.pump(const Duration(seconds: 5));
    await frames(t);
    expect(find.text('Compris !'), findsOneWidget);
    expect(find.text('Suivant'), findsOneWidget);
    stalled.gate.complete();
    await frames(t);
    expect(checker.checked, hasLength(1));
    expect(t.takeException(), isNull);
  });

  testWidgets('an audio lesson waits for feedback without creating its own report', (t) async {
    final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.notUnderstood), ...List.filled(50, _ok)]);
    final reporter = FakeReporter([_feedback]);
    final c = await launch(t, '/audio/$_cafe', checker, reporter);
    await tap(t, 'Passer');
    await frames(t);
    await t.tap(find.bySemanticsLabel('Lecture'));
    final mic = find.byKey(const ValueKey('round-microphone'));
    for (var tick = 0; tick < 450 && find.text('Leçon terminée').evaluate().isEmpty; tick++) {
      await t.pump(const Duration(milliseconds: 500));
      if (mic.evaluate().isEmpty) continue;
      await say(t);
      if (checker.checked.length == 1) {
        expect(find.text('Pas tout à fait'), findsOneWidget);
        await tap(t, 'Refaire');
        await say(t);
      }
      expect(find.text('Compris !'), findsOneWidget);
      await tap(t, 'Suivant');
    }
    expect(find.text('Leçon terminée'), findsOneWidget);
    expect(reporter.calls, isEmpty);
    expect(c.read(lessonHistoryProvider), isEmpty);
    expect(find.text('Voir mon bilan'), findsNothing);
  });

  testWidgets('five misses advance, skip identical repeats and save the weak phrase for the mission', (t) async {
    const miss = SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'Капучино');
    final checker = FakeChecker([
      const SpeechVerdict(SpeechVerdictKind.noSpeech),
      miss,
      null,
      const SpeechVerdict(SpeechVerdictKind.unsure),
      ...List.filled(8, miss),
      _ok,
      _ok,
    ]);
    final reporter = FakeReporter([_feedback]);
    final c = await launch(t, '/episode/$_cafe', checker, reporter);
    // A new learner reaches the café from the completed basics.
    final path = c.read(appStateProvider).learner.journey!;
    c.read(appStateProvider.notifier).setJourney(path.visit('first/${Journey.basicsKey}/done'));
    await frames(t);
    await say(t);
    expect(find.textContaining('Essai '), findsNothing);
    // Neither silence nor an unavailable check consumes a try.
    for (final count in [1, 2, 3, 4]) {
      await say(t);
      if (count == 2) {
        expect(find.textContaining('Essai '), findsNothing);
        final clip = checker.checked.last.$1;
        await tap(t, 'Renvoyer');
        expect(checker.checked.last.$1, same(clip));
      }
      // The try and what was heard share one line under the verdict.
      expect(find.textContaining('Essai $count sur 5'), findsOneWidget);
      canRetry(t);
    }
    await say(t);
    expect(find.textContaining('On avance'), findsOneWidget);
    await frames(t);
    expect(find.text('Refaire'), findsNothing);
    expect(c.read(appStateProvider).learner.journey!.support, hasLength(1));
    for (int i = 1; i <= 5; i++) {
      await say(t);
      if (i < 5) {
        expect(find.textContaining('Essai $i sur 5'), findsOneWidget);
        canRetry(t);
      }
    }
    await frames(t);
    expect(find.text('Entraînement terminé'), findsOneWidget);
    expect(find.text('Voir mon bilan'), findsNothing);
    expect(find.text('Suivant'), findsNothing);
    expect(reporter.calls, isEmpty);
    expect(c.read(lessonHistoryProvider), isEmpty);
    // Home says a scene is worth saying again; the pathway says which one. (Its conversation is held here: until
    // then the scene is the step to open now, and its phrase is said again there first.)
    c.read(appStateProvider.notifier).setJourney(c.read(appStateProvider).learner.journey!.visit('talk/$_cafe'));
    c.read(appRouterProvider).go('/');
    await frames(t);
    expect(find.text('1 à reprendre'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('home-path')));
    await frames(t);
    expect(find.text('À reprendre à l’oral'), findsOneWidget);
    expect(find.bySemanticsLabel('À reprendre à l’oral. Rejouer : Commander au café'), findsOneWidget);
    await fullCafe(t, c);
    final result = c.read(lessonHistoryProvider).single;
    expect(result.lines.where((line) => line.deferred), hasLength(2));
    await tap(t, 'Bilan de mission · 2/4');
    expect(find.text('À travailler'), findsOneWidget);
    expect(find.byType(RecordTake), findsOneWidget);
    await t.scrollUntilVisible(
      find.textContaining('Mot à reprendre · пожалуйста'),
      120,
      scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first,
    );
    expect(find.textContaining('Mot à reprendre · пожалуйста'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the full conversation plays on after five tries per prompt and the last one goes to the review', (t) async {
    const miss = SpeechVerdict(SpeechVerdictKind.notUnderstood);
    final checker = FakeChecker(List.filled(10, miss, growable: true));
    final c = await launch(t, '/episode/$_cafe?full=1', checker, FakeReporter([_feedback]), expert: true);
    for (int turn = 0; turn < 2; turn++) {
      for (int i = 1; i <= 5; i++) {
        await say(t);
        if (i < 5) canRetry(t);
      }
      await frames(t);
    }
    expect(find.text('Bilan de mission · 0/2'), findsOneWidget);
    expect(find.text('Entraînement terminé'), findsOneWidget);
    expect(c.read(appStateProvider).learner.journey!.independent, isEmpty);
    expect(c.read(appStateProvider).learner.journey!.support, hasLength(2));
    expect(c.read(lessonHistoryProvider).single.lines.every((line) => line.deferred), isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('silence, uncertainty and a failed check do not record success or advance the lesson', (t) async {
    final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.noSpeech), const SpeechVerdict(SpeechVerdictKind.unsure), null]);
    final c = await launch(t, '/episode/$_cafe', checker, FakeReporter([]));
    final forward = find.byKey(const ValueKey('story-forward'));
    await say(t);
    expect(forward, findsNothing);
    await say(t);
    expect(find.text('Je n’ai pas bien compris'), findsOneWidget);
    canRetry(t);
    await say(t);
    expect(find.text('Impossible de vérifier cette prise.'), findsOneWidget);
    expect(find.text('Renvoyer'), findsOneWidget);
    // The lesson has not moved on by itself. The learner may go on without a verdict: that button says so.
    expect(forward, findsNothing);
    expect(find.byTooltip('Continuer sans validation'), findsOneWidget);
    canRetry(t);
    expect(c.read(speakingStatsProvider), isEmpty);
    expect(c.read(lessonHistoryProvider), isEmpty);
    expect(c.read(appStateProvider).learner.journey!.visits, isEmpty);
    expect(t.takeException(), isNull);
  });
}
