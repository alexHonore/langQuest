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

Future<void> say(WidgetTester t, {String submit = 'Envoyer'}) async {
  final mic = find.byKey(const ValueKey('round-microphone')).last;
  await t.ensureVisible(mic);
  final gesture = await t.startGesture(t.getCenter(mic));
  await frames(t);
  await gesture.up();
  await frames(t);
  await tap(t, submit);
}

Future<ProviderContainer> launch(WidgetTester t, String path, SpeechChecker? checker, FakeReporter reporter, {FakeTake Function()? take, bool expert = false}) async {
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
  if (path.startsWith('/episode/')) await tap(t, 'Entrer dans la scène');
  return c;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('basics checks each reply, includes the published greeting only in one pronunciation request and saves weaknesses', (t) async {
    final checker = FakeChecker([_ok, const SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'Чай'), _ok]);
    final reporter = FakeReporter([_feedback]);
    final c = await launch(t, '/episode/$_cafe?basics=1', checker, reporter);
    await say(t);
    expect(checker.checked.single.$2.expressionId, contains('russian_ch1:'));
    expect(find.text('Compris !'), findsOneWidget);
    await tap(t, 'Apprendre à dire merci');
    await say(t);
    expect(find.text('Pas tout à fait'), findsOneWidget);
    expect(find.textContaining('« Чай »'), findsOneWidget);
    expect(find.text('Reconnaître à l’oreille'), findsNothing);
    expect(reporter.calls, isEmpty);
    await tap(t, 'Refaire');
    await say(t);
    expect(checker.checked.last.$2.excerpt, 'Спасибо!');
    await tap(t, 'Reconnaître à l’oreille');
    await tap(t, 'Bonjour !');
    expect(find.text('Voir mon bilan'), findsOneWidget);
    expect(reporter.calls.single.takes.single.referenceId, checker.checked.first.$2.expressionId);
    final review = c.read(lessonHistoryProvider).single;
    expect(review.understood, 2);
    expect(review.lines.last.retried, isTrue);
    expect(c.read(missionTakesProvider), isEmpty);
    await tap(t, 'Voir mon bilan');
    expect(find.text('Bilan oral'), findsOneWidget);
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
    expect(find.text('Mes bilans oraux'), findsOneWidget);
    await tap(t, 'Les bases');
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('La voyelle')), findsOneWidget);
    expect(reporter.calls, hasLength(1));
    expect(t.takeException(), isNull);
  });

  testWidgets('café reports the missing word, keeps corrections and never requests pronunciation against a longer phrase', (t) async {
    final checker = FakeChecker([_ok, const SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'Капучино'), _ok, _ok]);
    final reporter = FakeReporter([]);
    final c = await launch(t, '/episode/$_cafe', checker, reporter);
    await say(t);
    await tap(t, 'Passer à la phrase');
    await say(t);
    await tap(t, 'Refaire');
    await say(t);
    await tap(t, 'Essayer en situation');
    await say(t);
    expect(checker.checked.last.$2.excerpt, 'Капучино, пожалуйста.');
    expect(reporter.calls, isEmpty);
    expect(c.read(speakingStatsProvider)['russian|fr']?.understood, 3);
    expect(c.read(appStateProvider).learner.journey!.independent, isEmpty);
    final turn = find.descendant(of: find.byType(TurnLayout), matching: find.byType(Scrollable)).first;
    expect(t.state<ScrollableState>(turn).position.maxScrollExtent, 0, reason: 'The result and its replay buttons fit above the next action.');
    await tap(t, 'Voir mon bilan');
    expect(find.textContaining('Mot à reprendre · пожалуйста'), findsOneWidget);
    expect(find.text('À travailler'), findsOneWidget);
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
    await tap(t, 'Voir mon bilan');
    await tap(t, 'Réessayer');
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('La voyelle')), findsOneWidget);
    expect(reporter.calls, hasLength(2));
    expect(c.read(missionTakesProvider), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('an audio lesson waits for feedback and includes spoken turns in its report', (t) async {
    final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.notUnderstood), ...List.filled(50, _ok)]);
    final reporter = FakeReporter([_feedback]);
    final c = await launch(t, '/audio/$_cafe', checker, reporter);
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
    expect(reporter.calls.single.takes, isNotEmpty);
    expect(c.read(lessonHistoryProvider).single.mode, SpokenLesson.audio);
    await tap(t, 'Voir mon bilan');
    expect(find.text('Rythme régulier.'), findsOneWidget);
  });

  testWidgets('silence, uncertainty and a failed check do not record success or advance the lesson', (t) async {
    final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.noSpeech), const SpeechVerdict(SpeechVerdictKind.unsure), null]);
    final c = await launch(t, '/episode/$_cafe', checker, FakeReporter([]));
    await say(t);
    expect(find.text('Passer à la phrase'), findsNothing);
    await say(t);
    expect(find.text('Je n’ai pas bien compris'), findsOneWidget);
    await tap(t, 'Refaire');
    await say(t);
    expect(find.text('Impossible de vérifier cette prise.'), findsOneWidget);
    expect(find.text('Passer à la phrase'), findsNothing);
    expect(c.read(speakingStatsProvider), isEmpty);
    expect(c.read(lessonHistoryProvider), isEmpty);
    expect(c.read(appStateProvider).learner.journey!.visits, isEmpty);
    expect(t.takeException(), isNull);
  });
}
