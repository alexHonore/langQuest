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
import 'package:langquest_mobile/features/adventure/beginner_lesson.dart';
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

  MissionLearnPlan planFor(String id, String scene) {
    final course = testBundle.course(id, 'fr')!;
    final mission = course.missions.firstWhere((m) => m.blueprintKey == scene);
    return buildLearnPlan(mission: mission, track: course.track, source: 'fr');
  }

  test('the whole debate accepts nuanced answers and rejects opposite or unrelated responses', () {
    final plan = planFor('english', 'friendly_debate');
    final turns = Episode.of(plan, complete: true)!.turns;
    final samples = [
      ('I see your point, but I’m not entirely convinced.', 'I am convinced.'),
      ('Personally, I think the city centre is more exciting.', 'The suburbs are more fun.'),
      ("You can walk everywhere, so you don’t need a car.", 'You need a car.'),
      ("That's a fair point.", 'You do not have a point.'),
      ('How do you feel about commuting?', 'Do you drive?'),
    ];
    expect(turns.length, samples.length);
    for (final (i, t) in turns.indexed) {
      final (yes, no) = samples[i];
      expect(t.match(yes, flexible: plan), t.model, reason: yes);
      expect(t.match(no, flexible: plan), isNull, reason: no);
      expect(t.match('Please', flexible: plan), isNull);
      expect(t.match('I disagree that you are wrong', flexible: plan), isNull);
    }
    expect(turns.first.match('I’m not sure I agree with you.', flexible: plan), isNotNull);
    expect(turns.first.match('I am sure I agree with you.', flexible: plan), isNull);
    expect(turns.first.match('I don’t fully agree.', flexible: plan), isNotNull);
    expect(turns.first.match('I am not convinced, but I actually agree.', flexible: plan), isNull);
  });

  test('flexible responses are scoped to the situation, language and reply', () {
    for (final (id, reply) in [
      ('russian', 'По-моему, в городе интереснее.'),
      ('lingala', 'Okanisi nini mpo na bomoi ya Kin?'),
      ('arabic-moroccan', 'بصح كتشوف البادية حسن؟'),
      ('swahili', 'Sikubaliani nawe.'),
      ('chinese-simplified', '我认为咖啡比茶好喝。'),
      ('spanish-spain', '¿De verdad crees que allí se vive mejor?'),
      ('spanish-latin-american', '¿De verdad crees que se vive mejor allá?'),
    ]) {
      final plan = planFor(id, 'friendly_debate');
      final turns = Episode.of(plan, complete: true)!.turns;
      expect(turns.where((t) => t.match(reply, flexible: plan) != null), hasLength(1), reason: id);
      expect(turns.where((t) => t.match('I am not convinced.', flexible: plan) != null), isEmpty);
    }
    final cafe = planFor('russian', 'cafe_order_drink');
    final first = Episode.of(cafe, complete: true)!.turns.first;
    expect(first.match('Можно капучино?', flexible: cafe), first.model);
    expect(first.match('Можно капучино?', flexible: null), isNull);
    expect(first.match('Мне не нужен капучино', flexible: cafe), isNull);
    expect(first.match('Мне капучино, пожалуйста.', flexible: cafe), first.model);
    expect(first.match('Mozhno kapuchino?', flexible: cafe), first.model);
    expect(first.match('Можно чай?', flexible: cafe), isNull);
  });

  test('full weekend conversations continue after the first invitation', () {
    for (final track in ['russian', 'swahili', 'lingala', 'chinese-simplified', 'arabic-moroccan', 'spanish-spain', 'spanish-latin-american']) {
      final plan = planFor(track, 'make_weekend_plans');
      expect(Episode.of(plan)!.turns, hasLength(1));
      expect(Episode.of(plan, complete: true)!.turns.length, greaterThan(2), reason: track);
    }
  });

  testWidgets('an unfamiliar line later in the course is taught and checked before its first take, including on re-entry', (t) async {
    const route = '/episode/russian_lost_luggage?continued=1';
    final c = await _run(t, StartingLevel.beginner, route);
    await completeWords(t, 'lost_luggage');
    final plan = planFor('russian', 'lost_luggage');
    final answer = plan.shortMeaningOf(BeginnerLesson.of(plan)!.steps.first.model);
    final mic = find.byKey(const ValueKey('round-microphone'));
    expect(find.text(answer), findsOneWidget);
    expect(mic, findsNothing);
    await t.tap(find.text('Vérifier le sens'));
    await _wait(t);
    final buttons = find.byType(OutlinedButton);
    final wrong = buttons.evaluate().map((e) => (e.widget as OutlinedButton)).singleWhere((b) => (b.child as Text).data != answer);
    await t.tap(find.byWidget(wrong));
    await _wait(t);
    expect(find.text('Réessayez'), findsOneWidget);
    expect(mic, findsNothing);
    await t.tap(find.text('Revoir l’expression'));
    await _wait(t);
    await t.tap(find.text('Vérifier le sens'));
    await _wait(t);
    await t.tap(find.text(answer));
    await _wait(t);
    expect(mic, findsOneWidget);
    final learner = c.read(appStateProvider).learner;
    expect(learner.xpByDay, isEmpty);
    expect(learner.journey!.independent, isEmpty);
    expect(learner.journey!.episodesPractised, 0);
    c.read(appRouterProvider).go('/');
    await _wait(t);
    c.read(appRouterProvider).go(route);
    await _wait(t);
    expect(mic, findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('short review does not hide the Easy two-way exercises after a level change', (t) async {
    final c = await _run(t, StartingLevel.basics, '/episode/$_key?continued=1');
    expect(find.text('Rappel express'), findsOneWidget);
    await t.tap(find.text('À vous de jouer'));
    await _wait(t);
    for (var i = 0; i < 3; i++) {
      expect(find.text('Comment le dire ?'), findsOneWidget);
      final words = SceneWords.forScene('russian', 'cafe_order_drink').first.words;
      final correct = words.firstWhere((w) => find.text(w.idea.fr).evaluate().isNotEmpty);
      await t.tap(find.text(correct.latin!));
      await _wait(t);
    }
    expect(find.text('Voir la réponse'), findsOneWidget);
    final path = c.read(appStateProvider).learner.journey!;
    expect(path.visits, {'recall/cafe_order_drink'});
    c.read(appStateProvider.notifier).setJourney(path.preferences(StartingLevel.beginner, Goal.everyday, 10));
    await _wait(t);
    expect(find.text('Les mots de la scène'), findsOneWidget);
    await t.tap(find.text('À vous de jouer'));
    await _wait(t);
    expect(find.text('Quelle image correspond ?'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('conversation opens with the meaning, not a compulsory model, and has a partial hint', (t) async {
    await _run(t, StartingLevel.conversational, '/episode/russian_make_weekend_plans?continued=1');
    final model = Episode.of(planFor('russian', 'make_weekend_plans'), complete: true)!.turns.first.model;
    expect(find.byKey(const ValueKey('reply-goal')), findsOneWidget);
    expect(find.text(model.romanization!), findsNothing);
    expect(find.text('Voir la réponse'), findsNothing);
    final hint = find.text('Indice');
    await t.tap(hint);
    await _wait(t);
    expect(find.byKey(const ValueKey('reply-starter')), findsOneWidget);
    expect(find.text(model.romanization!), findsNothing);
    await t.tap(find.text('Voir un exemple'));
    await _wait(t);
    expect(find.text(model.romanization!), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('an unrecognised paraphrase can be compared, never silently credited', (t) async {
    final c = await _run(t, StartingLevel.expert, '/episode/$_debate?continued=1');
    await t.tap(find.text('Écrire plutôt'));
    await _wait(t);
    await t.enterText(find.byType(TextField), 'I can see the appeal, though I still have reservations.');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _wait(t);
    await t.tap(find.text('Comparer avec un exemple'));
    await _wait(t);
    expect(find.textContaining("I'm not so sure"), findsOneWidget);
    await t.tap(find.text('Même idée · Continuer sans note'));
    await _wait(t);
    expect(find.text(_opinion), findsOneWidget);
    final learner = c.read(appStateProvider).learner;
    expect(learner.journey!.independent, isEmpty);
    expect(learner.xpByDay, isEmpty);
    expect(c.read(lessonHistoryProvider), isEmpty);
  });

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
    expect(find.textContaining("I'm not so sure"), findsNothing);
    expect(find.byKey(const ValueKey('reply-starter')), findsOneWidget);
    await t.tap(find.text('Voir un exemple'));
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

  testWidgets('uncertain audio cannot pass on the strength of a possible paraphrase', (t) async {
    final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.unsure, heard: 'I am not convinced.')]);
    final c = await _run(t, StartingLevel.expert, '/episode/$_debate?continued=1', checker: checker);
    final hold = await t.startGesture(t.getCenter(find.byKey(const ValueKey('round-microphone'))));
    await _wait(t);
    await hold.up();
    await _wait(t);
    await t.tap(find.text('Envoyer'));
    await _wait(t);
    expect(checker.checked.single.$2.expressionId, endsWith(':disagree'));
    expect(find.text('Je n’ai pas bien compris'), findsOneWidget);
    expect(find.text('Compris !'), findsNothing);
    expect(find.text(_opinion), findsNothing);
    expect(c.read(appStateProvider).learner.journey!.independent, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('the direct expert mission shows the same response objective', (t) async {
    await _run(t, StartingLevel.expert, '/mission/$_debate');
    expect(find.text(_doubt), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
