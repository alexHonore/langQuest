// Reads the content bundle from disk (dart:io): VM only.
@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/content/learner_name.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/learn/learn_content.dart';
import 'package:langquest_mobile/features/learn/learn_providers.dart';
import 'package:langquest_mobile/features/onboarding/arrival_screen.dart';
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
  await t.pump();
  await t.tap(f.first);
  await settle(t);
}

ProviderContainer containerOf(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));

void usePhone(WidgetTester t) {
  t.view.physicalSize = const Size(390 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('the learner’s first name', () {
    test('goes into the blank of their own introduction, wherever the line is shown, and keeps the course’s recording', () {
      final line = nameLineOf(testBundle, 'spanish-spain')!;
      expect(line.text, 'Me llamo …');
      final named = withLearnerName(testBundle, 'Alex');
      final filled = named.mission('es_greet_and_introduce')!.expressions.singleWhere((e) => e.id == line.id);
      expect(filled.text, 'Me llamo Alex');
      expect(filled.forms.map((f) => f.text), everyElement('Me llamo Alex'));
      expect(filled.meaningIn('fr')!.meaning, "Je m'appelle Alex");
      expect(filled.meaningIn('en')!.meaning, 'My name is Alex');
      expect(filled.personal, isTrue);
      expect(line.personal, isFalse);
      // Never rebuilt from word tiles or compared word for word: the name is the learner's own.
      expect(hasPlaceholder(filled), isTrue);
      expect(named.referenceFor(filled.id), testBundle.referenceFor(line.id));
      // The course as written keeps its blank; a mission without one is untouched.
      expect(testBundle.mission('es_greet_and_introduce')!.expressions.singleWhere((e) => e.id == line.id).text, 'Me llamo …');
      expect(identical(named.mission('es_cafe_order_drink'), testBundle.mission('es_cafe_order_drink')), isTrue);
    });

    test('Japanese: no space in the line; in its meaning the name stands apart from the words around it', () {
      final named = withLearnerName(testBundle, 'Alex');
      final line = named.mission('ja_greet_and_introduce')!.expressions.singleWhere((e) => e.personal);
      expect(line.text, '私はAlexです');
      expect(line.meaningIn('en')!.meaning, 'I am Alex');
      // Written « Je suis… / Je m'appelle… » (its narration is recorded that way): never « Je suisAlex ».
      expect(line.meaningIn('fr')!.meaning, "Je suis Alex / Je m'appelle Alex");
      expect(line.meaningIn('fr')!.literal, 'Moi (wa) Alex suis.');
    });

    test('Darija: the name goes into the script and into its Latin letters', () {
      final named = withLearnerName(testBundle, 'Alex');
      final line = named.mission('ary_greet_and_introduce')!.expressions.singleWhere((e) => e.personal);
      expect(line.text, 'سميتي Alex');
      expect(line.romanization, 'smiti Alex');
    });

    test('a line with an example name is not the learner’s, and without a name nothing changes', () {
      // At work (chapter 3) the learner plays a new colleague with a name of their own: an example, not a blank.
      final example = testBundle.mission('italian_talk_about_work')!.expressions.firstWhere((e) => e.byLearner && e.intentKey == 'introduce_name');
      expect(example.text, contains('Sam Martin'));
      expect(leavesNameBlank(example), isFalse);
      expect(withLearnerName(testBundle, 'Alex').mission('italian_talk_about_work')!.expressions.firstWhere((e) => e.id == example.id).text, example.text);
      expect(identical(withLearnerName(testBundle, null), testBundle), isTrue);
      expect(identical(withLearnerName(testBundle, ''), testBundle), isTrue);
    });

    test('the app’s course follows the name the learner gives, and forgets it with them', () async {
      final container = await testContainer();
      addTearDown(container.dispose);
      final notifier = container.read(appStateProvider.notifier)..enroll('spanish-spain', 'fr');
      String introduction() => nameLineOf(container.read(appStateProvider).content, 'spanish-spain')?.text ?? 'filled';
      expect(introduction(), 'Me llamo …');
      notifier.setFirstName('  Alex ');
      expect(container.read(appStateProvider).learner.firstName, 'Alex');
      expect(introduction(), 'filled');
      expect(
        container.read(appStateProvider).content.mission('es_greet_and_introduce')!.expressions.where((e) => e.personal).map((e) => e.text),
        ['Me llamo Alex'],
      );
      notifier.setFirstName('');
      expect(container.read(appStateProvider).learner.firstName, isNull);
      expect(introduction(), 'Me llamo …');
    });
  });

  group('how a course in another script is written', () {
    test('each choice: what leads, and what is under it', () {
      const text = 'Здравствуйте!';
      const latin = 'Zdravstvuyte!';
      expect(writtenAs(ScriptDisplay.nativeFirst, text, latin), (lead: text, under: latin, latinLeads: false));
      expect(writtenAs(ScriptDisplay.latinFirst, text, latin), (lead: latin, under: text, latinLeads: true));
      expect(writtenAs(ScriptDisplay.nativeOnly, text, latin), (lead: text, under: null, latinLeads: false));
      expect(writtenAs(ScriptDisplay.latinOnly, text, latin), (lead: latin, under: null, latinLeads: true));
      // A line without Latin letters is written as it is, whatever the choice.
      for (final display in ScriptDisplay.values) {
        expect(writtenAs(display, text, null), (lead: text, under: null, latinLeads: false), reason: display.name);
      }
      final line = testBundle.mission('russian_greet_and_introduce')!.expressions.first;
      expect(line.displayLabel(display: ScriptDisplay.nativeFirst), 'Здравствуйте!, Zdravstvuyte!');
      expect(line.displayLabel(display: ScriptDisplay.latinFirst), 'Zdravstvuyte!, Здравствуйте!');
      expect(line.displayLabel(display: ScriptDisplay.nativeOnly), 'Здравствуйте!');
      expect(line.displayLabel(display: ScriptDisplay.latinOnly), 'Zdravstvuyte!');
    });

    test('word tiles are in the script itself only for a learner who reads it alone, in a script that spaces its words', () {
      expect(tilesInOwnScript('Cyrl', ScriptDisplay.nativeOnly), isTrue);
      expect(tilesInOwnScript('Cyrl', ScriptDisplay.nativeFirst), isFalse);
      expect(tilesInOwnScript('Cyrl', ScriptDisplay.latinOnly), isFalse);
      expect(tilesInOwnScript('Jpan', ScriptDisplay.nativeOnly), isFalse);
      expect(tilesInOwnScript('Hans', ScriptDisplay.nativeOnly), isFalse);
    });

    test('the Russian lesson plan builds its tiles in Cyrillic for a learner who reads Cyrillic alone', () async {
      final container = await testContainer();
      addTearDown(container.dispose);
      final notifier = container.read(appStateProvider.notifier)..enroll('russian', 'fr');
      const mission = 'russian_greet_and_introduce';
      expect(container.read(learnPlanProvider(mission))!.ownScriptTiles, isFalse);
      notifier.setScriptDisplay('russian', ScriptDisplay.nativeOnly);
      final plan = container.read(learnPlanProvider(mission))!;
      expect(plan.ownScriptTiles, isTrue);
      final line = plan.phrases.first;
      expect(plan.tileSourceOf(line), line.text);
      notifier.setScriptDisplay('russian', ScriptDisplay.latinFirst);
      final latin = container.read(learnPlanProvider(mission))!;
      expect(latin.ownScriptTiles, isFalse);
      expect(latin.tileSourceOf(line), line.romanization);
    });

    test('saved per course: another course keeps its own choice', () async {
      final container = await testContainer();
      addTearDown(container.dispose);
      final notifier = container.read(appStateProvider.notifier)
        ..enroll('russian', 'fr')
        ..enroll('japanese', 'fr')
        ..setScriptDisplay('russian', ScriptDisplay.latinOnly);
      expect(container.read(appStateProvider).learner.scriptFor('japanese'), ScriptDisplay.nativeFirst);
      notifier.switchCourse('russian|fr');
      expect(container.read(appStateProvider).scriptDisplay, ScriptDisplay.latinOnly);
      notifier.switchCourse('japanese|fr');
      expect(container.read(appStateProvider).scriptDisplay, ScriptDisplay.nativeFirst);
    });
  });

  testWidgets('first course in Cyrillic: Melo greets in Russian, asks the first name and how Russian is written, then the warm-up', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    containerOf(t).read(appRouterProvider).go('/course/russian?from=fr');
    await settle(t);
    await tapText(t, 'Start this course');
    expect(containerOf(t).read(appRouterProvider).state.matchedLocation, '/arrival');
    // Melo's greeting (and the line each choice is shown on).
    expect(find.text('Здравствуйте!'), findsWidgets);
    expect(find.text('What’s your first name?'), findsOneWidget);
    expect(find.text('How should it be written?'), findsOneWidget);
    for (final choice in ['Cyrillic letters', 'Both, Cyrillic letters first', 'Both, Latin letters first', 'Latin letters']) {
      expect(find.text(choice), findsOneWidget, reason: choice);
    }
    await t.enterText(find.byType(TextField), '  Alex ');
    await settle(t);
    // Russian's first introduction leaves a blank for the learner's name: Melo shows it with theirs.
    expect(find.text('This is how you’ll introduce yourself:'), findsOneWidget);
    expect(find.text('Меня зовут Alex'), findsOneWidget);
    expect(find.text('Menya zovut Alex'), findsOneWidget);
    expect(find.text("Je m'appelle Alex"), findsOneWidget);
    await tapText(t, 'Latin letters');
    expect(containerOf(t).read(appStateProvider).learner.scriptFor('russian'), ScriptDisplay.latinOnly);
    expect(find.text('Menya zovut Alex'), findsOneWidget);
    expect(find.text('Меня зовут Alex'), findsNothing, reason: 'written in Latin letters alone, as chosen');
    await tapText(t, 'Let’s go');
    final learner = containerOf(t).read(appStateProvider).learner;
    expect(learner.firstName, 'Alex');
    expect(learner.choseScriptFor('russian'), isTrue);
    expect(find.text('Hello, Alex!'), findsOneWidget);
    expect(find.text('Try your first phrase'), findsOneWidget);
    // The warm-up phrase in Latin letters alone.
    final phrase = containerOf(t).read(learnPlanProvider('russian_greet_and_introduce'))!.phrases.first;
    expect(find.text(phrase.romanization!), findsOneWidget);
    expect(find.text(phrase.text), findsNothing);
  });

  testWidgets('skipping leaves both questions unanswered: no name, Cyrillic first, and the question waits for Settings', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    containerOf(t).read(appRouterProvider).go('/course/russian?from=fr');
    await settle(t);
    await tapText(t, 'Start this course');
    await t.enterText(find.byType(TextField), 'Alex');
    await settle(t);
    await tapText(t, 'Skip');
    final learner = containerOf(t).read(appStateProvider).learner;
    expect(learner.firstName, isNull);
    expect(learner.choseScriptFor('russian'), isFalse);
    expect(find.text('Try your first phrase'), findsOneWidget);
    expect(find.textContaining('Hello,'), findsNothing);
  });

  testWidgets('the warm-up phrase is written as chosen: Latin letters above Cyrillic, or Cyrillic alone', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    final container = containerOf(t);
    final notifier = container.read(appStateProvider.notifier)
      ..enroll('russian', 'fr')
      ..setScriptDisplay('russian', ScriptDisplay.latinFirst);
    container.read(appRouterProvider).go('/warmup');
    await settle(t);
    final phrase = container.read(learnPlanProvider('russian_greet_and_introduce'))!.phrases.first;
    expect(t.getTopLeft(find.text(phrase.romanization!)).dy, lessThan(t.getTopLeft(find.text(phrase.text)).dy));
    notifier.setScriptDisplay('russian', ScriptDisplay.nativeFirst);
    await settle(t);
    expect(t.getTopLeft(find.text(phrase.text)).dy, lessThan(t.getTopLeft(find.text(phrase.romanization!)).dy));
    notifier.setScriptDisplay('russian', ScriptDisplay.nativeOnly);
    await settle(t);
    expect(find.text(phrase.text), findsOneWidget);
    expect(find.text(phrase.romanization!), findsNothing);
  });

  testWidgets('Settings: the first name and how the active course is written can be changed', (t) async {
    usePhone(t);
    await t.pumpWidget(await testApp());
    await settle(t);
    final container = containerOf(t);
    container.read(appStateProvider.notifier).enroll('russian', 'fr');
    await settle(t);
    container.read(appRouterProvider).go('/account');
    await settle(t);
    final field = find.widgetWithText(TextField, 'Your first name');
    await t.ensureVisible(field);
    await t.pump();
    await t.enterText(field, 'Sam');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await settle(t);
    expect(container.read(appStateProvider).learner.firstName, 'Sam');
    expect(find.text('Writing: Russian'), findsOneWidget);
    await tapText(t, 'Both, Latin letters first');
    expect(container.read(appStateProvider).learner.scriptFor('russian'), ScriptDisplay.latinFirst);
    // A course in Latin letters has nothing to choose.
    container.read(appStateProvider.notifier).enroll('spanish-spain', 'fr');
    await settle(t);
    expect(find.textContaining('Writing:'), findsNothing);
  });

  testWidgets('the arrival screen: tap targets are labelled and big enough', (t) async {
    final semantics = t.ensureSemantics();
    usePhone(t);
    await t.pumpWidget(await testApp(prefs: {LearnerStore.key: jsonEncode(const LearnerState(reduceMotion: true).toJson())}));
    final container = containerOf(t);
    container.read(appStateProvider.notifier).enroll('russian', 'fr');
    container.read(appRouterProvider).go(arrivalRoute(state: container.read(appStateProvider), firstRun: true, next: '/warmup'));
    await t.pumpAndSettle();
    expect(find.text('How should it be written?'), findsOneWidget);
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    // Each choice is one node a screen reader can say, with whether it is chosen.
    expect(
      t.getSemantics(find.text('Both, Cyrillic letters first')),
      isSemantics(label: 'Both, Cyrillic letters first', isButton: true, hasCheckedState: true, isChecked: true, isInMutuallyExclusiveGroup: true, hasTapAction: true),
    );
    semantics.dispose();
  });
}
