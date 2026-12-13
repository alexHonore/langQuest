@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/backend/narrator.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/lesson_speech.dart';
import 'package:langquest_mobile/features/adventure/episode.dart';
import 'package:langquest_mobile/features/adventure/reply_goal.dart';
import 'package:langquest_mobile/features/adventure/scene_words.dart';
import 'package:langquest_mobile/features/learn/learn_content.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'recording_fakes.dart';
import 'support.dart';
import 'word_steps.dart';

const _doubt = 'Vous avez des doutes. Comment le dire poliment ?';
const _opinion = 'Dites que le centre-ville est plus sympa.';
const _debate = 'en_friendly_debate';
const _key = 'russian_cafe_order_drink';

Future<void> _wait(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<ProviderContainer> _run(WidgetTester t, StartingLevel level, String path, {SpeechChecker? checker}) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...await testOverrides(adventure: true),
        takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
        speechCheckerProvider.overrideWithValue(checker),
      ],
      child: const LangQuestApp(),
    ),
  );
  final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
  c.read(appStateProvider.notifier)
    ..setReduceMotion(true)
    ..enroll(level == StartingLevel.expert ? 'english' : 'russian', 'fr')
    ..setJourney(Journey(level: level, goal: Goal.everyday));
  c.read(appRouterProvider).go(path);
  await _wait(t);
  return c;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('every course and chapter has distinct illustrated words, script readings and a goal for every expert turn', () {
    final art = Directory('assets/words').listSync().map((f) => f.path).toSet();
    expect(testBundle.tracks, hasLength(30));
    for (final track in testBundle.tracks) {
      for (final source in ['fr', 'en']) {
        final course = testBundle.course(track.id, source);
        if (course == null) continue;
        for (final m in course.missions) {
          final plan = buildLearnPlan(mission: m, track: track, source: source);
          for (final turn in Episode.of(plan, complete: true)?.turns ?? const <EpisodeTurn>[]) {
            for (final reply in turn.replies) {
              final goal = replyGoal(narrationWords(source)!, plan, reply);
              expect(plan.promptMeaningOf(reply), isNotEmpty, reason: reply.id);
              expect(goal, isNotEmpty);
              expect(goal, isNot(contains('«  »')));
            }
          }
          final decks = SceneWords.forScene(track.id, m.blueprintKey, full: true);
          expect(decks, isNotEmpty, reason: m.key);
          for (final deck in [...decks, ...SceneWords.forScene(track.id, m.blueprintKey, basics: true)]) {
            final words = deck.words;
            expect(words.length, inInclusiveRange(2, 3));
            expect(words.map((w) => w.idea.picture).toSet().length, words.length, reason: m.key);
            expect(words.map((w) => normalizeForCompare(w.text)).toSet().length, words.length, reason: m.key);
            final meanings = <String>{};
            for (final (i, w) in words.indexed) {
              final line = deck.expression(i);
              if (deck.clipFor(track.id, i) case final clip?) expect(File(clip).existsSync(), isTrue, reason: clip);
              expect(art.contains('assets/words/${w.idea.picture}.png'), isTrue, reason: w.idea.picture);
              if (track.usesRomanization) expect(line.romanization, isNotNull, reason: line.text);
              expect(meanings.add(line.meaningIn(source)!.meaning), isTrue, reason: m.key);
            }
          }
        }
      }
    }
  });

  test('speaker forms, isolated audio and exact-locale fallback agree with the upcoming line', () {
    final course = testBundle.course('russian', 'fr')!;
    final cafe = SceneWords.forScene('russian', 'cafe_order_drink', full: true, form: SpeakerForm.feminine);
    expect(cafe.last.words.first.text, 'Я хотела бы');
    expect(cafe.first.clipFor('russian', 1), endsWith('russian-please.mp3'));
    final lines = course.missions.expand((m) => m.expressions);
    expect(cafe.first.audioFor(0, lines.where((line) => line.text.contains('пожалуйста'))), isNull);
    final intro = SceneWords.forScene('russian', 'meet_neighbour', form: SpeakerForm.feminine);
    expect(intro.single.words.first.text, 'Соседка');
    expect(intro.single.words.last.text, 'Новая');
  });

  testWidgets('missed words return once, both directions precede speaking and no lesson points or report are awarded', (t) async {
    final c = await _run(t, StartingLevel.beginner, '/episode/$_key?continued=1');
    await completeWords(t, 'cafe_order_drink', missFirst: true);
    final learner = c.read(appStateProvider).learner;
    expect(learner.journey!.visits, {'words/cafe_order_drink'});
    expect(learner.journey!.episodesPractised, 0);
    expect(learner.xpByDay, isEmpty);
    expect(c.read(lessonHistoryProvider), isEmpty);
    expect(find.byKey(const ValueKey('round-microphone')), findsOneWidget);
    c.read(appRouterProvider).go('/');
    await _wait(t);
    c.read(appRouterProvider).go('/episode/$_key?continued=1');
    await _wait(t);
    expect(find.byKey(const ValueKey('practise-words')), findsNothing);
    expect(find.text('Kapuchino'), findsOneWidget);
  });

  testWidgets('late chapters and direct lesson links teach words first, skipping does not mark a set learned', (t) async {
    final c = await _run(t, StartingLevel.beginner, '/learn/russian_lost_luggage/scene');
    expect(find.text('Chemodan'), findsOneWidget);
    expect(find.text('La valise'), findsOneWidget);
    await t.tap(find.text('Passer'));
    await _wait(t);
    expect(c.read(appStateProvider).learner.journey!.visits, isEmpty);
    c.read(appRouterProvider).go('/episode/russian_lost_luggage?continued=1');
    await _wait(t);
    await completeWords(t, 'lost_luggage');
    expect(find.byKey(const ValueKey('practise-words')), findsNothing);
  });

  testWidgets('Marcus makes a statement, the goal supplies the task and the hint stays optional for typed replies', (t) async {
    await _run(t, StartingLevel.expert, '/episode/$_debate?continued=1');
    expect(find.text('Honestly, living in the suburbs is way better.'), findsOneWidget);
    expect(find.text(_doubt), findsOneWidget);
    expect(find.textContaining("I'm not so sure"), findsNothing);
    await t.tap(find.text('Indice'));
    await _wait(t);
    expect(find.textContaining("I'm not so sure"), findsOneWidget);
    await t.tap(find.text('Indice'));
    await _wait(t);
    await t.tap(find.text('Écrire plutôt'));
    await _wait(t);
    expect(find.text(_doubt), findsWidgets);
    await t.enterText(find.byType(TextField), 'I am sure.');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _wait(t);
    expect(find.byType(TextField), findsOneWidget);
    await t.enterText(find.byType(TextField), 'I’m not convinced!');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _wait(t);
    expect(find.text(_opinion), findsOneWidget);
    expect(find.textContaining("I'm not so sure"), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a recognized equivalent moves the debate forward without invented verified mastery', (t) async {
    final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: "I'm not sure I agree.")]);
    final c = await _run(t, StartingLevel.expert, '/episode/$_debate?continued=1', checker: checker);
    final hold = await t.startGesture(t.getCenter(find.byKey(const ValueKey('round-microphone'))));
    await _wait(t);
    await hold.up();
    await _wait(t);
    await t.tap(find.text('Envoyer'));
    await _wait(t);
    expect(checker.checked.single.$2.expressionId, endsWith(':disagree'));
    expect(find.text('Compris !'), findsOneWidget);
    await t.tap(find.text('Suivant'));
    await _wait(t);
    expect(find.text(_opinion), findsOneWidget);
    expect(find.textContaining("I'm not so sure"), findsNothing);
    expect(c.read(appStateProvider).learner.journey!.independent, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('the direct expert mission shows the same response objective', (t) async {
    await _run(t, StartingLevel.expert, '/mission/$_debate');
    expect(find.text(_doubt), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
