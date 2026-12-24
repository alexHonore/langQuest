@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/features/accent_lab/accent_choice.dart';
import 'package:langquest_mobile/features/games/abc_round.dart';
import 'package:langquest_mobile/features/games/abc_words.dart';
import 'package:langquest_mobile/features/games/game_pool.dart';
import 'package:langquest_mobile/features/learn/learn_widgets.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'support.dart';

const _path = Journey(level: StartingLevel.beginner, goal: Goal.everyday);
Future<void> frames(WidgetTester t) async {
  for (int i = 0; i < 7; i++) {
    await t.pump(const Duration(milliseconds: 95));
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('each course has distinct ABCs choices, source meanings and readings for other scripts', () {
    expect(testBundle.tracks, isNotEmpty);
    for (final track in testBundle.tracks) {
      expect(hasAbcs(track.id), isTrue, reason: track.id);
      for (final topic in AbcTopic.values) {
        final words = topic.words(track.id);
        expect(words, hasLength(topic.count));
        for (final term in words) {
          expect(term.text.trim(), isNotEmpty);
          expect(term.meaningIn('fr')?.meaning, isNotEmpty);
          expect(term.meaningIn('en')?.meaning, isNotEmpty);
          if (track.primaryScript != 'Latn') expect(term.romanization, isNotEmpty, reason: track.id);
        }
        expect(words.map((e) => e.text).toSet(), hasLength(topic.count), reason: track.id);
        expect(words.map((e) => e.romanization ?? e.text).toSet(), hasLength(topic.count), reason: track.id);
      }
    }
    expect(AbcTopic.directions.words('russian').first.text, 'налево');
    expect(AbcTopic.days.words('swahili').first.text, 'Jumatatu');
    expect(AbcTopic.numbers.words('chinese-simplified').last.text, '十');
  });

  test('both directions are taught and missed prompts come back exactly once', () {
    for (final topic in AbcTopic.values) {
      for (int i = 0; i < topic.groups.length; i++) {
        final round = AbcRound(topic, i, 101);
        final seen = <AbcPrompt>{};
        while (!round.done) {
          final prompt = round.current;
          expect(seen.add(prompt), isTrue);
          expect(round.choices, unorderedEquals(topic.indices(i)));
          final wrong = round.choices.firstWhere((item) => item != prompt.word);
          round.choose(wrong);
          round.choose(wrong);
          round.advance();
          expect(round.current, prompt);
          round.choose(prompt.word);
          expect(round.correct, isTrue);
          round.advance();
        }
        expect(round.length, topic.groups[i] * 4);
        expect(round.score, 0);
      }
    }
  });

  test('ABC stats survive reload, are course-specific and share the daily experience limit', () async {
    final container = await testContainer(adventure: true);
    addTearDown(container.dispose);
    container.read(appStateProvider.notifier)
      ..enroll('russian', 'fr')
      ..setJourney(_path);
    const course = 'russian|fr';
    final games = container.read(gameStatsProvider.notifier);
    expect(games.finishAbc(course, AbcTopic.numbers, 0, 4).xp, isTrue);
    expect(games.finishAbc(course, AbcTopic.numbers, 0, 5).xp, isFalse);
    expect(games.finishAbc(course, AbcTopic.colors, 1, 8).xp, isFalse);
    container.invalidate(gameStatsProvider);
    final restored = container.read(gameStatsProvider.notifier);
    expect(restored.abcLearned(course, AbcTopic.numbers), 3);
    expect(restored.abcRecord(course, AbcTopic.numbers, 0).best, 5);
    expect(restored.abcLearned('russian|en', AbcTopic.numbers), 0);
    expect(container.read(appStateProvider).useLessonIcons, isFalse);
    restored.clear();
    expect(restored.abcLearned(course, AbcTopic.numbers), 0);
  });

  testWidgets('Play pairs ABC and Accent Lab with course progress and resumes the next ABC set', (t) async {
    await t.pumpWidget(await testApp(adventure: true));
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    final learner = c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(_path);
    final semantics = t.ensureSemantics();
    final router = c.read(appRouterProvider)..go('/play');
    await frames(t);
    expect(t.getCenter(find.text('Les ABC')).dy, t.getCenter(find.text('Accent Lab')).dy);
    // The tiles show a picture and a name; how far along each is, is read out.
    expect(find.bySemanticsLabel('Les ABC. 0 mots sur 30. Nombres'), findsOneWidget);
    expect(find.bySemanticsLabel('Accent Lab. Entraînez-vous à former les sons. 0 / 12'), findsOneWidget);
    final stats = c.read(gameStatsProvider.notifier);
    for (final group in AbcTopic.numbers.groups.indexed) {
      stats.finishAbc('russian|fr', AbcTopic.numbers, group.$1, 5);
    }
    final lab = c.read(appStateProvider).lab!;
    learner.updateAccentLab('russian|fr', lab.locale, practised: lab.keyFor(lab.sounds.first));
    await frames(t);
    expect(find.bySemanticsLabel('Les ABC. 11 mots sur 30. Jours de la semaine'), findsOneWidget);
    expect(find.bySemanticsLabel('Accent Lab. Entraînez-vous à former les sons. 1 / 12'), findsOneWidget);
    await t.tap(find.text('Les ABC'));
    await frames(t);
    expect(router.state.matchedLocation, '/play/abc/days');
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    await t.tap(find.text('Accent Lab'));
    await frames(t);
    expect(router.state.matchedLocation, '/play/accents');
    semantics.dispose();
  });

  testWidgets('day one Play has ABCs, left/right is playable and finishing it unlocks no mission', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(await testApp(adventure: true));
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(_path);
    c.read(appRouterProvider).go('/play');
    await frames(t);
    expect(find.text('Les ABC'), findsOneWidget);
    expect(c.read(gamePoolProvider), isEmpty);
    Future<void> tap(Finder find) async {
      await t.tap(find);
      await frames(t);
    }

    await tap(find.text('Directions'));
    expect(find.text('налево'), findsOneWidget);
    expect(find.text('nalevo'), findsOneWidget);
    await tap(find.text('À vous de jouer'));
    for (int i = 0; i < 4; i++) {
      final left = i < 2 ? find.text('налево').evaluate().isNotEmpty : find.text('à gauche').evaluate().isNotEmpty;
      if (i == 2) {
        expect(find.bySemanticsLabel('nalevo, налево'), findsOneWidget);
        expect(find.bySemanticsLabel('napravo, направо'), findsOneWidget);
      }
      if (i == 1) {
        await tap(find.text('Revoir les mots'));
        expect(find.text('налево'), findsWidgets);
        expect(find.text('направо'), findsWidgets);
        await tap(find.byTooltip('Fermer').last);
        expect(find.text('Quel est le sens de ce mot ?'), findsOneWidget);
        expect(find.text(left ? 'налево' : 'направо'), findsOneWidget);
      }
      await tap(find.byKey(ValueKey('abc-choice-${left ? 0 : 1}')));
      expect(find.text('C’est ça !'), findsOneWidget);
      await tap(find.text('Suivant'));
    }
    expect(find.text('Série réussie !'), findsOneWidget);
    expect(c.read(gameStatsProvider.notifier).abcLearned('russian|fr', AbcTopic.directions), 2);
    expect(c.read(appStateProvider).progress.stops, isEmpty);
    await tap(find.text('Série suivante'));
    expect(find.text('вверх'), findsOneWidget);
    await tap(find.byTooltip('Fermer'));
    // Back on Play, the tile's line has moved; how far along the set is, is read out, not written.
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Directions. 2 mots sur 4'), findsOneWidget);
    for (final title in ['Nombres', 'Jours de la semaine', 'Couleurs']) {
      await tap(find.text(title));
      expect(find.byType(TargetText), findsWidgets);
      await tap(find.text('À vous de jouer'));
      expect(find.text('Quel est le sens de ce mot ?'), findsOneWidget);
      await tap(find.byTooltip('Fermer'));
    }
    expect(t.takeException(), isNull);
  });
}
