// Reads the content bundle from disk (dart:io): VM only. Pure logic shared with web is covered by srs_test.dart.
@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/learning/srs.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/learn/learn_content.dart';
import 'package:langquest_mobile/features/learn/learn_logic.dart';
import 'package:langquest_mobile/features/learn/learn_widgets.dart';
import 'package:langquest_mobile/features/learn/practice_session.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'support.dart';

/// Pump frames for [ms] (the app has endless ambient animations, so `pumpAndSettle` would never return).
Future<void> settle(WidgetTester t, [int ms = 900]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text);
  expect(f, findsWidgets, reason: 'no "$text" on screen');
  await t.ensureVisible(f.first);
  // ensureVisible jumps without laying out: pump so the tap lands where the widget now is.
  await t.pump();
  await t.tap(f.first);
  await settle(t);
}

ProviderContainer containerOf(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));

void usePhone(WidgetTester t, {double width = 390, double height = 844}) {
  t.view.physicalSize = Size(width * 3, height * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('first-run redirect rules', () {
    expect(redirectFor('/', hasEnrollment: false), '/welcome');
    expect(redirectFor('/missions', hasEnrollment: false), '/welcome');
    expect(redirectFor('/course/japanese', hasEnrollment: false), isNull);
    expect(redirectFor('/catalog', hasEnrollment: false), isNull);
    expect(redirectFor('/welcome/courses', hasEnrollment: true), '/');
    expect(redirectFor('/review', hasEnrollment: true), isNull);
  });

  testWidgets('first run: search French-taught courses, review the offer and start learning', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    expect(find.text('Learn a language by using it'), findsOneWidget);

    await tapText(t, 'Choose a course');
    expect(find.text('What do you want to learn?'), findsOneWidget);
    expect(find.text('Arabic (Moroccan)'), findsOneWidget);
    // Explanations start in the interface's language (English here); the selector moves to French-taught courses.
    expect(t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'English')).selected, isTrue);
    await tapText(t, 'French');
    expect(t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'French')).selected, isTrue);
    await t.enterText(find.byType(TextField), 'espagne');
    await settle(t);
    expect(find.text('Spanish (Spain-Castilian)'), findsOneWidget);
    expect(find.text('Spanish (Latin American)'), findsNothing);

    await tapText(t, 'Spanish (Spain-Castilian)');
    expect(find.text('What this course includes'), findsOneWidget);
    expect(find.text('Mission pathway (24 missions)'), findsOneWidget);
    await tapText(t, 'What this course includes');
    await t.scrollUntilVisible(find.text('Live conversation with AI characters'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Native-speaker review'), findsOneWidget);

    await tapText(t, 'Start this course');
    expect(containerOf(t).read(appStateProvider).activeCourse?.id, 'spanish-spain|fr');
    // Melo greets in Spanish and asks the learner's first name: Spanish is written in Latin letters, nothing else to ask.
    expect(find.text('Hola, buenos días.'), findsOneWidget);
    expect(find.text('What’s your first name?'), findsOneWidget);
    expect(find.text('How should it be written?'), findsNothing);
    await t.enterText(find.byType(TextField), 'Alex');
    await settle(t);
    // Their own introduction, with its meaning in French (the course's instruction language).
    expect(find.text('Me llamo Alex'), findsOneWidget);
    expect(find.text("Je m'appelle Alex"), findsOneWidget);
    await tapText(t, 'Let’s go');
    expect(containerOf(t).read(appStateProvider).learner.firstName, 'Alex');
    // The first run ends with a warm-up: the course's first phrase, unscored.
    expect(find.text('Hello, Alex!'), findsOneWidget);
    expect(find.text('Try your first phrase'), findsOneWidget);
    expect(find.text('Hola, buenos días.'), findsOneWidget);
    expect(find.text('Bonjour.'), findsOneWidget);
    await tapText(t, 'Start learning');
    expect(find.text('Learn · Saluer et se présenter'), findsOneWidget);
    await t.tap(find.byTooltip('Close'));
    await settle(t);
    expect(find.text('from French'), findsOneWidget);
    expect(find.text('Start: Learn'), findsOneWidget);
    // Screen readers (and the web build's semantics) find the hero's button as a button of its own, not merged into the card.
    expect(find.bySemanticsLabel('Start: Learn'), findsOneWidget);
    // Only tabs backed by something real: no Listen, no Speak.
    expect(find.bySemanticsLabel('Learn'), findsOneWidget);
    expect(find.bySemanticsLabel('Play'), findsOneWidget);
    expect(find.bySemanticsLabel('Progress'), findsOneWidget);
    expect(find.bySemanticsLabel('Listen'), findsNothing);
    expect(find.bySemanticsLabel('Speak'), findsNothing);
  });

  for (final textScale in [1.0, 2.0]) {
    testWidgets('a whole mission node: scene → cards → practice session → mission → review queue and XP (text ×$textScale)', (t) async {
      usePhone(t);
      // Also at the largest text size a device can ask for (Android's 200%): every step still fits or scrolls.
      t.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final clock = TestClock();
      await t.pumpWidget(await testApp(clock: clock));
      await settle(t);
      final container = containerOf(t);
      container.read(appStateProvider.notifier).enroll('spanish-spain', 'en');
      await settle(t);

      final mission = testBundle.mission('es_greet_and_introduce')!;
      final plan = buildLearnPlan(mission: mission, track: testBundle.track('spanish-spain')!, source: 'en', character: testBundle.characterOf(mission));

      Future<void> resumeFromHome() async {
        await t.tap(find.byTooltip('Close'));
        await settle(t);
        await tapText(t, 'Resume lesson');
      }

      await tapText(t, 'View mission');
      expect(find.text('Lucía'), findsWidgets, reason: 'the mission character is on the path');
      await t.tap(find.byTooltip('Back'));
      await settle(t);
      await tapText(t, 'Start: Learn');

      // The episode's cold open: the situation, who the learner meets, what they will be able to say.
      expect(find.text('Who you’ll meet'), findsOneWidget);
      expect(find.text('What you’ll be able to say'), findsOneWidget);
      for (final x in plan.exchanges.take(3)) {
        expect(find.text(plan.meaningOf(x.answer)), findsOneWidget);
      }
      await tapText(t, 'Enter the scene');

      // L1 scene: every line is shown with its meaning; the learner shadows their own lines.
      for (final (i, line) in plan.sceneLines.indexed) {
        expect(find.text(line.expression.text), findsOneWidget);
        expect(find.text(plan.meaningOf(line.expression)), findsOneWidget);
        await tapText(t, line.byLearner ? 'I said it' : (line == plan.sceneLines.last ? 'Learn the phrases' : 'Next'));
        if (i == 0) await resumeFromHome();
      }

      // L3 cards.
      for (var i = 0; i < plan.phrases.length; i++) {
        expect(find.text(plan.phrases[i].text), findsOneWidget);
        await tapText(t, i == plan.phrases.length - 1 ? 'Practise' : 'Next phrase');
        if (i == 0) await resumeFromHome();
      }
      expect(container.read(appStateProvider).stopsDone(mission.key), {PathStop.learn});

      // Practice, step by step, as the session lays it out (no voice here: nothing is asked by ear). One question is
      // answered wrong on purpose: it comes back at the end.
      final steps = buildPracticeSession(plan);
      expect(steps.whereType<PairsStep>(), hasLength(plan.pairRounds.length));
      expect(steps.whereType<ChoiceStep>().map((s) => s.question.kind).toSet(), {ChoiceKind.listen, ChoiceKind.reverse});
      expect(steps.whereType<TrueFalseStep>(), isNotEmpty);
      expect(steps.whereType<GapStep>(), isNotEmpty);
      expect(steps.whereType<BuildStep>(), hasLength(1));
      expect(steps.whereType<TypeStep>(), hasLength(1), reason: 'Spanish is written with the keyboard’s own letters');
      final missed = steps.whereType<ChoiceStep>().first;
      var builds = 0;
      Finder bankTile(String w) => find.descendant(of: find.byType(Wrap).last, matching: find.text(w)).first;
      Future<void> play(PracticeStep step, {bool wrongly = false}) async {
        switch (step) {
          case PairsStep(:final pairs):
            expect(find.text('Match each phrase with its meaning'), findsOneWidget);
            for (final e in pairs) {
              await tapText(t, e.text);
              await tapText(t, plan.shortMeaningOf(e));
            }
            expect(find.text('All matched!'), findsOneWidget);
            await tapText(t, find.text('Next round').evaluate().isNotEmpty ? 'Next round' : 'Continue');
            return;
          case ChoiceStep(:final question):
            // Listen questions are read instead when no voice can say the phrase (as in this test).
            expect(find.text(question.kind == ChoiceKind.listen ? 'What does it mean?' : 'Which one says this?'), findsOneWidget);
            String label(Expression e) => question.kind == ChoiceKind.listen ? plan.shortMeaningOf(e) : e.text;
            await tapText(t, label(wrongly ? question.options.firstWhere((o) => o != question.expression) : question.expression));
          case TrueFalseStep(:final isTrue):
            expect(find.text('Is this what it means?'), findsOneWidget);
            await tapText(t, isTrue ? 'Yes' : 'No');
          case GapStep(:final gap):
            expect(find.text('Complete the sentence'), findsOneWidget);
            await tapText(t, gap.answer);
          case BuildStep(:final tiles):
            expect(find.text('Build the sentence'), findsOneWidget);
            // The first sentence: a wrong order is refused, the right one accepted.
            if (builds++ == 0) {
              for (final w in tiles.answer.reversed) {
                await t.tap(bankTile(w));
                await settle(t, 300);
              }
              await tapText(t, 'Check');
              expect(find.text('Not quite — tap a word to take it back.'), findsOneWidget);
              for (final w in tiles.answer.reversed) {
                await t.tap(find.descendant(of: find.byType(Wrap).first, matching: find.text(w)).first);
                await settle(t, 300);
              }
            }
            for (final w in tiles.answer) {
              await t.tap(bankTile(w));
              await settle(t, 300);
            }
            await tapText(t, 'Check');
          case TypeStep(:final expression):
            expect(find.text('Write this phrase'), findsOneWidget);
            // Typed without capitals or punctuation: only the words count.
            await t.enterText(find.byType(TextField), normalizeForCompare(expression.text));
            await settle(t, 300);
            await tapText(t, 'Check');
        }
        expect(find.text(wrongly ? 'Not quite' : 'That’s it!'), findsOneWidget);
        expect(find.text('It comes back at the end.'), wrongly ? findsOneWidget : findsNothing);
        await tapText(t, 'Continue');
      }

      for (final step in steps) {
        await play(step, wrongly: step == missed);
        if (step == missed) await resumeFromHome();
      }
      // The question missed is asked once more, and says so.
      expect(find.text('Once more'), findsOneWidget);
      await play(missed);

      final questions = steps.where((s) => s.subject != null).length;
      expect(find.text('Practice done'), findsOneWidget);
      // The sentence checked in the wrong order first counts, like the question missed.
      expect(find.text('${questions - 2} of $questions right the first time'), findsOneWidget);
      expect(find.text('Worth another look'), findsOneWidget);
      expect(container.read(appStateProvider).stopsDone(mission.key), {PathStop.learn, PathStop.practise});
      // The way on is the mission's round of play; the mission itself stays one tap away.
      expect(find.textContaining('Play: '), findsOneWidget);
      await tapText(t, 'Start the mission');

      // Mission: pick a wrong option once on the first exchange, then the right ones; say each out loud.
      // The replies are reached by their key: the thread above keeps the lines already exchanged.
      Future<void> reply(Expression e) async {
        final f = find.descendant(of: find.byKey(const ValueKey('replies')), matching: find.text(e.text));
        await t.ensureVisible(f.first);
        await t.tap(f.first);
        await settle(t);
      }

      for (final (i, x) in plan.exchanges.indexed) {
        if (i == 0) {
          await reply(x.options.firstWhere((o) => o != x.answer));
          expect(find.text('Not quite — think of what you practised.'), findsOneWidget);
        }
        await reply(x.answer);
        expect(find.text('Say it out loud'), findsOneWidget);
        await tapText(t, 'I said it');
        if (i == 0) await resumeFromHome();
        // The exchange joins the thread of the conversation.
        if (i < plan.exchanges.length - 1) expect(find.text(x.answer.text), findsWidgets);
      }
      expect(find.text('What you used'), findsOneWidget);
      await tapText(t, 'Complete the mission (+50 XP)');
      expect(find.text('Mission completed!'), findsOneWidget);
      expect(find.text('+50 XP'), findsOneWidget);

      final s = container.read(appStateProvider);
      expect(s.progress.isMissionCompleted(mission.key), isTrue);
      expect(s.learner.xpTotal, 2 * XpAmounts.stepCompleted + XpAmounts.missionCompleted);
      expect(s.progress.cards.length, plan.exchanges.length);
      expect(
        s.progress.cards[plan.exchanges.first.answer.id]!.difficulty,
        greaterThan(s.progress.cards[plan.exchanges.last.answer.id]!.difficulty),
        reason: 'the exchange answered wrong first was rated hard',
      );

      // Next mission is now open.
      await tapText(t, 'Next mission');
      expect(find.text('Ordering at the bar'), findsWidgets);
    });
  }

  testWidgets('a second course opens Home directly: the warm-up belongs to the first run', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    containerOf(t).read(appStateProvider.notifier).enroll('spanish-spain', 'en');
    await settle(t);
    containerOf(t).read(appRouterProvider).go('/course/japanese');
    await settle(t);
    await tapText(t, 'Start this course');
    expect(containerOf(t).read(appStateProvider).activeCourse?.id, 'japanese|fr');
    // A course in another script asks once how it is written; the first name belongs to the first run.
    expect(find.text('How should it be written?'), findsOneWidget);
    expect(find.text('What’s your first name?'), findsNothing);
    await tapText(t, 'Let’s go');
    expect(containerOf(t).read(appStateProvider).learner.choseScriptFor('japanese'), isTrue);
    expect(find.text('Try your first phrase'), findsNothing);
    expect(find.text('Start: Learn'), findsOneWidget);
    // Nothing left to ask: Home directly, for a course in Latin letters and for one already answered.
    for (final course in ['italian', 'japanese']) {
      containerOf(t).read(appRouterProvider).go('/course/$course');
      await settle(t);
      await tapText(t, course == 'japanese' ? 'Continue this course' : 'Start this course');
      expect(find.text('How should it be written?'), findsNothing, reason: course);
      expect(find.text('Start: Learn'), findsOneWidget, reason: course);
    }
  });

  testWidgets('Home tells what comes next: the next two missions, with who the learner meets there', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    containerOf(t).read(appStateProvider.notifier).enroll('spanish-spain', 'en');
    await settle(t);
    final course = containerOf(t).read(appStateProvider).activeCourse!;
    final first = course.missions.first;
    // The next mission's character waits in its place.
    expect(find.byWidgetPredicate((w) => w is CharacterBadge && w.name == testBundle.characterOf(first)!.name), findsWidgets);
    await t.scrollUntilVisible(find.text('Coming up'), 200, scrollable: find.byType(Scrollable).first);
    await t.pump();
    for (final mission in course.missions.skip(1).take(2)) {
      expect(find.text(mission.titleIn('en')!), findsOneWidget);
      if (testBundle.characterOf(mission) case final who?) expect(find.text('with ${who.name}'), findsWidgets);
    }
    expect(find.text(course.missions[3].titleIn('en')!), findsNothing, reason: 'two at most');
  });

  testWidgets('a locked mission says what to finish first', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    containerOf(t).read(appStateProvider.notifier).enroll('japanese', 'en');
    await settle(t);
    await tapText(t, 'Your pathway');
    // Each chapter says it is a draft.
    expect(find.textContaining('AI-drafted chapter'), findsWidgets);
    // The pathway: how far the chapter is, and the next mission with the stop to take.
    expect(find.text('0 of 4 missions done'), findsOneWidget);
    expect(find.text('Start: Learn'), findsOneWidget);
    await tapText(t, 'Ordering at a café');
    expect(find.text('Finish “Greet and introduce yourself” first'), findsOneWidget);
    expect(containerOf(t).read(appRouterProvider).state.matchedLocation, '/missions', reason: 'the locked node did not open');
    // The next mission opens directly at its first activity.
    await t.scrollUntilVisible(find.text('Greet and introduce yourself'), -200, scrollable: find.byType(Scrollable).first);
    await t.pump();
    await tapText(t, 'Greet and introduce yourself');
    expect(find.text('Learn · Greet and introduce yourself'), findsOneWidget);
  });

  testWidgets('French interface, Darija from French: right-to-left script with Arabizi, no voice controls', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp(device: 'fr'));
    await settle(t);
    expect(find.text('Apprenez une langue en la pratiquant'), findsOneWidget);
    await tapText(t, 'Choisir un cours');
    expect(find.text('Arabe (marocain)'), findsOneWidget);
    expect(t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'français')).selected, isTrue);
    await t.enterText(find.byType(TextField), 'marocain');
    await settle(t);
    await tapText(t, 'Arabe (marocain)');
    await tapText(t, 'Ce que ce cours comprend');
    await t.scrollUntilVisible(find.text('Des extraits audio pour les phrases du cours'), 200, scrollable: find.byType(Scrollable).first);
    await tapText(t, 'Commencer ce cours');
    // Melo asks the first name, then how Darija is written: its script, Arabizi, or both with one first.
    expect(find.text('Comment vous appelez-vous ?'), findsOneWidget);
    expect(find.text('Comment l’écrire ?'), findsOneWidget);
    for (final choice in ['Alphabet arabe', 'Les deux, alphabet arabe en premier', 'Les deux, lettres latines en premier', 'Lettres latines']) {
      expect(find.text(choice), findsOneWidget, reason: choice);
    }
    await t.enterText(find.byType(TextField), 'Alex');
    await settle(t);
    expect(find.text('smiti Alex'), findsOneWidget);
    await tapText(t, 'C’est parti');
    expect(containerOf(t).read(appStateProvider).learner.scriptFor('arabic-moroccan'), ScriptDisplay.nativeFirst);
    // The warm-up phrase, in French, without voice controls (no Darija voice).
    expect(find.text('Essayez votre première phrase'), findsOneWidget);
    expect(find.text('Écouter'), findsNothing);
    expect(find.text('Dites-la à voix haute. Rien n’est noté ici.'), findsOneWidget, reason: 'no "listen" without a voice');
    await tapText(t, 'Commencer à apprendre');
    // The episode's cold open, in French.
    expect(find.text('Ce que vous saurez dire'), findsOneWidget);
    await tapText(t, 'Entrer dans la scène');

    final salam = find.text('السلام عليكم');
    expect(salam, findsOneWidget);
    expect(t.widget<Text>(salam).textDirection, TextDirection.rtl);
    expect(find.text('salam 3likom'), findsOneWidget);
    expect(find.text('Bonjour (litt. « que la paix soit sur vous »).'), findsOneWidget);
    expect(find.text('Écouter'), findsNothing, reason: 'no device voice may speak Darija');
    expect(find.text('Voix de synthèse'), findsNothing);
  });

  testWidgets('review screen flow on a due card (light theme)', (t) async {
    usePhone(t);
    final clock = TestClock();
    await t.pumpWidget(await testApp(clock: clock));
    await settle(t);
    final container = containerOf(t);
    const id = 'es_es_ch1_arrival_madrid:es_cafe_order_drink:cafe_con_leche';
    container.read(appStateProvider.notifier)
      ..enroll('spanish-spain', 'en')
      ..completeMission('es_cafe_order_drink', {id: ReviewRating.good})
      ..setDarkMode(false);
    clock.advance(const Duration(minutes: 11));
    await settle(t);
    // Home rebuilds on the next state change; re-read the clock by toggling nothing but pumping a route change.
    container.read(appRouterProvider).go('/progress');
    await settle(t);
    container.read(appRouterProvider).go('/');
    await settle(t);
    expect(find.text('1 review due'), findsOneWidget);

    await tapText(t, 'Review');
    expect(find.text('A coffee with milk, please'), findsOneWidget);
    expect(find.text('Un café con leche, por favor.'), findsNothing, reason: 'the answer is hidden until revealed');
    await tapText(t, 'Show answer');
    expect(find.text('Un café con leche, por favor.'), findsOneWidget);
    await tapText(t, 'Good');
    expect(find.text('All caught up for today.'), findsOneWidget);
    final card = container.read(appStateProvider).progress.cards[id]!;
    expect(card.state, CardState.review);
    expect(card.due.isAfter(clock.now.add(const Duration(days: 1))), isTrue);
  });

  testWidgets('every tab and settings render in dark and light without layout errors', (t) async {
    usePhone(t, width: 360, height: 690);
    await t.pumpWidget(await testApp());
    await settle(t);
    final container = containerOf(t);
    container.read(appStateProvider.notifier).enroll('japanese', 'en');
    await settle(t);
    for (final dark in [true, false]) {
      container.read(appStateProvider.notifier).setDarkMode(dark);
      for (final route in ['/', '/missions', '/progress', '/account', '/catalog', '/course/arabic-moroccan', '/course/french', '/path/ja_cafe_order_drink']) {
        container.read(appRouterProvider).go(route);
        await settle(t, 400);
        expect(t.takeException(), isNull, reason: '$route dark=$dark');
      }
    }
    expect(find.text('Not available yet. Planned.'), findsNothing); // last route is a path
  });

  testWidgets('every screen holds up at the largest text size (200%) on a small phone', (t) async {
    usePhone(t, width: 360, height: 690);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(await testApp(prefs: {LearnerStore.key: jsonEncode(const LearnerState(reduceMotion: true).toJson())}));
    final container = containerOf(t);
    Future<void> visit(String route) async {
      container.read(appRouterProvider).go(route);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: route);
    }

    await visit('/welcome');
    await visit('/welcome/courses');
    container.read(appStateProvider.notifier).enroll('japanese', 'en');
    for (final route in [
      '/',
      '/missions',
      '/progress',
      '/account',
      '/catalog',
      '/course/arabic-moroccan',
      '/path/ja_greet_and_introduce',
      '/learn/ja_greet_and_introduce/scene',
      '/learn/ja_greet_and_introduce/cards',
      '/learn/ja_greet_and_introduce/practice',
      '/mission/ja_greet_and_introduce',
      '/speak/ja_greet_and_introduce',
      '/call/ja_greet_and_introduce',
      '/review',
      '/warmup',
    ]) {
      await visit(route);
    }
    // The mini-games, once there is something to play with.
    container.read(appStateProvider.notifier).completeStop('ja_greet_and_introduce', PathStop.learn);
    for (final route in ['/', '/path/ja_greet_and_introduce', '/play', '/play/memory', '/play/quick', '/play/dash']) {
      await visit(route);
    }
  });

  testWidgets('a stale link to a mission outside the course shows a way back, not a crash', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    final container = containerOf(t);
    container.read(appStateProvider.notifier).enroll('japanese', 'en');
    await settle(t);
    container.read(appRouterProvider).go('/learn/ary_cafe_order_drink/scene');
    await settle(t);
    expect(find.text('This mission is not part of your current course.'), findsOneWidget);
    await tapText(t, 'Back home');
    expect(GoRouter.of(t.element(find.byType(Scaffold).first)).state.matchedLocation, '/');
  });
}
