// Reads the content bundle from disk (dart:io): VM only.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/backend/ai_rest.dart';
import 'package:langquest_mobile/core/backend/pronunciation_coach.dart';
import 'package:langquest_mobile/core/backend/pronunciation_report.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/features/learn/learn_content.dart';
import 'package:langquest_mobile/features/learn/learn_logic.dart';
import 'package:langquest_mobile/features/learn/pronunciation_report_screen.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'recording_fakes.dart';
import 'support.dart';

/// Pump frames for [ms] (the mission's scene animates forever, so `pumpAndSettle` would never return).
Future<void> settle(WidgetTester t, [int ms = 900]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text);
  expect(f, findsWidgets, reason: 'no "$text" on screen');
  await t.ensureVisible(f.first);
  await t.tap(f.first);
  await settle(t);
}

Future<void> tapLabel(WidgetTester t, String label) async {
  final f = find.bySemanticsLabel(label);
  await t.ensureVisible(f.first);
  await t.tap(f.first);
  await settle(t);
}

/// What the AI would say: every phrase heard; [weak] ones hard to understand, the rest native-like.
PronunciationReport reportOf(String missionKey, List<KeptTake> takes, {required bool redo, Set<String> weak = const {}}) => PronunciationReport(
  missionKey: missionKey,
  redo: redo,
  lines: [
    for (final t in takes)
      ReportLine(
        phraseId: t.phraseId,
        feedback: PronunciationFeedback(
          score: weak.contains(t.phraseId) ? 48 : 92,
          band: weak.contains(t.phraseId) ? PronunciationBand.hardToUnderstand : PronunciationBand.nativeLike,
          matchesTarget: true,
          words: const [],
          tip: weak.contains(t.phraseId) ? 'Open the o more.' : '',
        ),
      ),
  ],
  score: redo ? 90 : 71,
  band: redo ? PronunciationBand.nativeLike : PronunciationBand.clearAccent,
  summary: redo ? 'Much clearer this time.' : 'Easy to follow, with one sound to work on.',
  strengths: const ['A natural rhythm.'],
  focus: [if (weak.isNotEmpty) ReportFocus(title: 'The open o', tip: 'Drop the jaw a little for the o.', phraseIds: weak.toList())],
  at: DateTime.utc(2026, 12, 11, 10),
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  const missionKey = 'es_greet_and_introduce';

  testWidgets('the mission\'s takes are listened to once, at its end; the report says what went well and leads to a focused redo', (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final semantics = t.ensureSemantics();
    final mission = testBundle.mission(missionKey)!;
    final plan = buildLearnPlan(mission: mission, track: testBundle.track('spanish-spain')!, source: 'en', character: testBundle.characterOf(mission));
    final weak = plan.exchanges.first.answer;
    final checker = FakeChecker([
      for (final x in plan.exchanges) SpeechVerdict(SpeechVerdictKind.understood, heard: x.answer.text),
      SpeechVerdict(SpeechVerdictKind.understood, heard: weak.text),
    ]);
    final reporter = FakeReporter([
      (key, takes, redo) => reportOf(key, takes, redo: redo, weak: {weak.id}),
      (key, takes, redo) => reportOf(key, takes, redo: redo),
    ])..gate = Completer<void>();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(),
          takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
          speechCheckerProvider.overrideWithValue(checker),
          pronunciationReporterProvider.overrideWithValue(reporter),
        ],
        child: const LangQuestApp(),
      ),
    );
    final container = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    final notifier = container.read(appStateProvider.notifier)..setReduceMotion(true);
    notifier.enroll('spanish-spain', 'en');
    notifier.completeStop(missionKey, PathStop.learn);
    notifier.completeStop(missionKey, PathStop.practise);
    container.read(appRouterProvider).go('/mission/$missionKey');
    await settle(t, 1500);

    for (final x in plan.exchanges) {
      await tapText(t, x.answer.text);
      await tapLabel(t, 'Record yourself');
      await tapLabel(t, 'Stop recording');
      expect(find.text('Understood!'), findsOneWidget);
      await tapText(t, 'I said it');
    }
    final replies = {for (final x in plan.exchanges) x.answer.id};
    expect(reporter.calls, isEmpty, reason: 'no AI listening while the mission is played');

    await tapText(t, 'Complete the mission (+50 XP)');
    expect(find.text('Mission completed!'), findsOneWidget);
    // One request, with every reply said: the latest take of each.
    expect(reporter.calls.single.missionKey, missionKey);
    expect(reporter.calls.single.takes.map((take) => take.phraseId).toSet(), replies);
    expect(find.text('LangQuest’s AI is listening to your ${replies.length} recordings…'), findsOneWidget);

    reporter.gate!.complete();
    await settle(t);
    expect(find.text('Your pronunciation'), findsOneWidget);
    expect(find.text('Clear, with an accent'), findsOneWidget);
    expect(find.text('A natural rhythm.'), findsOneWidget);
    expect(find.text('The open o'), findsOneWidget);
    expect(container.read(missionTakesProvider)[missionKey], isNull, reason: 'the takes are forgotten once reported');

    await tapText(t, 'See my report');
    expect(find.text('Pronunciation report'), findsOneWidget);
    expect(find.text('What went well'), findsOneWidget);
    expect(find.text('To work on'), findsOneWidget);
    expect(find.text('Drop the jaw a little for the o.'), findsOneWidget);
    expect(find.text('Phrase by phrase'), findsOneWidget);
    // The phrase to rework is open: its tip shows.
    expect(find.text('Open the o more.'), findsOneWidget);
    expect(find.textContaining('estimates, not measurements'), findsOneWidget);

    await tapText(t, 'Rework this phrase');
    expect(find.text('The phrases your report picked out. Listen, then say each one again.'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget, reason: 'nothing said yet: the redo just closes');
    await tapLabel(t, 'Record yourself');
    await tapLabel(t, 'Stop recording');
    expect(container.read(missionTakesProvider)['$missionKey#redo']!.keys, [weak.id]);

    await tapText(t, 'See how it went');
    expect(reporter.calls.last.redo, isTrue);
    expect(reporter.calls.last.takes.single.phraseId, weak.id);
    expect(find.text('Your second try'), findsOneWidget);
    expect(find.text('Much clearer this time.'), findsOneWidget);
    expect(find.text('First try: Clear, with an accent'), findsOneWidget);
    expect(find.text('Everything sounded clear: nothing to rework.'), findsOneWidget);
    // The mission's report stays as it was; the redo's is kept apart.
    expect(container.read(missionReportsProvider).keys, containsAll([missionKey, '$missionKey#redo']));
    semantics.dispose();
  });

  testWidgets('while LangQuest’s AI rests on the account, the report says until when, with nothing to retry until it is back', (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final mission = testBundle.mission(missionKey)!;
    final plan = buildLearnPlan(mission: mission, track: testBundle.track('spanish-spain')!, source: 'en', character: testBundle.characterOf(mission));
    // Midday UTC: the 1st wherever the test runs.
    final reporter = FakeReporter([(key, takes, redo) => throw PronunciationReportResting(DateTime.utc(2100, 1, 1, 12))]);
    await t.pumpWidget(
      ProviderScope(overrides: [...await testOverrides(), pronunciationReporterProvider.overrideWithValue(reporter)], child: const LangQuestApp()),
    );
    final container = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    container.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('spanish-spain', 'en');
    final said = plan.exchanges.first.answer;
    container
        .read(missionTakesProvider.notifier)
        .keep(missionKey, KeptTake(phraseId: said.id, referenceId: said.id, wav: Uint8List(44), peakLevelDb: -12, at: DateTime.utc(2026, 12, 11)));
    await container.read(reportRequestsProvider.notifier).request(chapterKey: mission.chapterKey, missionKey: missionKey);
    container.read(appRouterProvider).go(reportRoute(missionKey));
    await settle(t);

    expect(find.text('LangQuest’s AI is resting on your account until January 1. Everything else works as usual.'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.textContaining(r'$'), findsNothing, reason: 'no amount, ever');

    // Back: the report can be asked for again.
    container.read(aiRestProvider.notifier).restUntil(DateTime.now().subtract(const Duration(seconds: 1)));
    await settle(t);
    expect(find.text('Try again'), findsOneWidget);
  });
}
