// An Adventure episode counts: its phrases enter spaced review, the visit earns XP (so the day is active), and what
// was practised opens the games, the recall mix and the review of the short beginner phrases. The mission itself is
// completed only by its full dialogue.
@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/learning/srs.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/adventure/beginner_lesson.dart';
import 'package:langquest_mobile/features/adventure/practised_phrases.dart';
import 'package:langquest_mobile/features/adventure/story_next.dart';
import 'package:langquest_mobile/features/games/game_pool.dart';
import 'package:langquest_mobile/features/learn/learn_providers.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'call_fakes.dart' show FakeClipPlayer;
import 'support.dart';

const _cafe = 'russian_cafe_order_drink';
const _beginner = Journey(level: StartingLevel.beginner, goal: Goal.everyday);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// An Adventure learner of Russian taught in French, with the ids of the café's first learner lines.
  Future<(ProviderContainer, AppStateNotifier, List<String>)> learner(TestClock clock) async {
    final c = await testContainer(clock: clock, adventure: true);
    addTearDown(c.dispose);
    final n = c.read(appStateProvider.notifier)
      ..enroll('russian', 'fr')
      ..setJourney(_beginner);
    final mission = c.read(appStateProvider).activeCourse!.missions.firstWhere((m) => m.key == _cafe);
    return (c, n, [for (final e in mission.learnerExpressions.take(3)) e.id]);
  }

  test('an episode pays its XP once, a replay a step once a day, the basics a step; the mission stays open', () async {
    final clock = TestClock();
    final (c, n, lines) = await learner(clock);
    AppState state() => c.read(appStateProvider);

    expect(n.completeEpisode(Journey.basicsKey, {lines[0]: ReviewRating.hard}), (xp: XpAmounts.stepCompleted, newCards: 1));
    expect(n.completeEpisode(_cafe, {lines[0]: ReviewRating.hard, lines[1]: ReviewRating.good}), (xp: XpAmounts.episodeCompleted, newCards: 1));
    expect(state().learner.xpTotal, XpAmounts.stepCompleted + XpAmounts.episodeCompleted);
    expect(state().streak(clock.now), 1, reason: 'the day is active');
    expect(state().progress.isMissionCompleted(_cafe), isFalse, reason: 'only the full dialogue completes a mission');
    expect(state().progress.stops, isEmpty);

    // The same day again: practice, but no more XP and no new card.
    expect(n.completeEpisode(_cafe, {lines[1]: ReviewRating.hard}), (xp: 0, newCards: 0));
    expect(n.completeEpisode(Journey.basicsKey, {lines[0]: ReviewRating.hard}), (xp: 0, newCards: 0));

    // Another day: a replay is worth a step, and keeps the streak going.
    clock.advance(const Duration(days: 1));
    expect(n.completeEpisode(_cafe, {lines[2]: ReviewRating.hard}), (xp: XpAmounts.stepCompleted, newCards: 1));
    expect(state().streak(clock.now), 2);
    expect(state().learner.xpTotal, 2 * XpAmounts.stepCompleted + XpAmounts.episodeCompleted);
    expect(state().progress.isMissionCompleted(_cafe), isFalse);

    // Saved with the rest of the learner's progress.
    final saved = c.read(learnerStoreProvider).load().progressOf('russian|fr');
    expect(saved.episodeXpDay, {Journey.basicsKey: dayKey(testNow), _cafe: dayKey(clock.now)});
    expect(saved.cards.keys, unorderedEquals(lines));
  });

  test('the whole conversation is counted apart from its short scene: its own first time, then once a day', () async {
    final clock = TestClock();
    final (c, n, lines) = await learner(clock);
    AppState state() => c.read(appStateProvider);

    // The short scene, then its conversation on the same day: an episode's XP each.
    expect(n.completeEpisode(_cafe, {lines[0]: ReviewRating.hard}), (xp: XpAmounts.episodeCompleted, newCards: 1));
    expect(
      n.completeEpisode(_cafe, {lines[0]: ReviewRating.hard, lines[1]: ReviewRating.hard}, conversation: true),
      (xp: XpAmounts.episodeCompleted, newCards: 1),
    );
    expect(state().learner.xpTotal, 2 * XpAmounts.episodeCompleted);
    expect(state().progress.isMissionCompleted(_cafe), isFalse);

    // Again the same day: practice, and nothing more for either.
    expect(n.completeEpisode(_cafe, {lines[1]: ReviewRating.hard}, conversation: true), (xp: 0, newCards: 0));
    expect(n.completeEpisode(_cafe, {lines[0]: ReviewRating.hard}), (xp: 0, newCards: 0));

    // Read off the model to its end, a conversation earns nothing and keeps its first time for a real try.
    const greet = 'russian_greet_and_introduce';
    expect(n.completeEpisode(greet, {}, silent: true, conversation: true), (xp: 0, newCards: 0));
    expect(n.completeEpisode(greet, {}, conversation: true), (xp: XpAmounts.episodeCompleted, newCards: 0));

    // Another day: held again, it is worth a step.
    clock.advance(const Duration(days: 1));
    expect(n.completeEpisode(_cafe, {lines[2]: ReviewRating.hard}, conversation: true), (xp: XpAmounts.stepCompleted, newCards: 1));
    final saved = c.read(learnerStoreProvider).load().progressOf('russian|fr');
    expect(saved.episodeXpDay, {_cafe: dayKey(testNow), 'talk/$_cafe': dayKey(clock.now), 'talk/$greet': dayKey(testNow)});
  });

  test('a conversation said again from memory is counted apart too: its first time back, then once a day', () async {
    final clock = TestClock();
    final (c, n, lines) = await learner(clock);
    final said = {lines[0]: ReviewRating.good, lines[1]: ReviewRating.good};

    // Held, then said again from memory: an episode's XP each, and no card twice.
    expect(n.completeEpisode(_cafe, said, conversation: true), (xp: XpAmounts.episodeCompleted, newCards: 2));
    expect(n.completeEpisode(_cafe, said, conversation: true, again: true), (xp: XpAmounts.episodeCompleted, newCards: 0));
    expect(n.completeEpisode(_cafe, said, conversation: true, again: true), (xp: 0, newCards: 0));
    // Read off the model, coming back earns nothing and keeps its first time.
    const greet = 'russian_greet_and_introduce';
    expect(n.completeEpisode(greet, {}, silent: true, conversation: true, again: true), (xp: 0, newCards: 0));
    expect(n.completeEpisode(greet, {}, conversation: true, again: true), (xp: XpAmounts.episodeCompleted, newCards: 0));

    // Another day: said again once more, it is worth a step.
    clock.advance(const Duration(days: 1));
    expect(n.completeEpisode(_cafe, said, conversation: true, again: true), (xp: XpAmounts.stepCompleted, newCards: 0));
    final saved = c.read(learnerStoreProvider).load().progressOf('russian|fr');
    expect(saved.episodeXpDay, {'talk/$_cafe': dayKey(testNow), 'again/$_cafe': dayKey(clock.now), 'again/$greet': dayKey(testNow)});
  });

  test('the conversation is a step of its own wherever it has more to say than the short scene', () async {
    final (c, _, _) = await learner(TestClock());
    const taxi = 'russian_take_taxi';
    const basics = Journey(level: StartingLevel.basics, goal: Goal.everyday);
    const fluent = Journey(level: StartingLevel.conversational, goal: Goal.everyday);
    int? turns(String key, Journey path) => conversationAfter(c.read(learnPlanProvider(key))!, path)?.turns.length;

    // A beginner's step-by-step café is followed by the two replies at the counter.
    expect(turns(_cafe, _beginner), 2);
    // One level up, the café's short scene already is that conversation: nothing is left to hold.
    expect(turns(_cafe, basics), isNull);
    // A scene played as an excerpt of a reply or two is followed by all of it.
    expect(turns(taxi, basics), greaterThan(2));
    expect(turns(taxi, _beginner), greaterThan(2));
    // An independent speaker plays the whole scene from the start.
    expect(turns(taxi, fluent), isNull);
    expect(turns(_cafe, fluent), isNull);
  });

  test('said alone starts as known and comes back later than the rest; an existing schedule is left alone', () async {
    final clock = TestClock();
    final (c, n, lines) = await learner(clock);
    n.completeEpisode(_cafe, {
      lines[0]: ReviewRating.good,
      lines[1]: ReviewRating.hard,
      'visit/russian/improvised': ReviewRating.hard,
      'word/chay': ReviewRating.hard,
    });
    var cards = c.read(appStateProvider).progress.cards;
    expect(cards.keys, unorderedEquals(lines.take(2)), reason: 'improvised lines and picture words have nothing to review from');
    final now = clock.now.toUtc();
    expect(cards[lines[0]]!.due.difference(now), const Duration(minutes: 10));
    expect(cards[lines[1]]!.due.difference(now), const Duration(minutes: 1));

    // Reviewed, then met again in a replay: the review's schedule stands.
    clock.advance(const Duration(minutes: 10));
    n.reviewCard(lines[0], ReviewRating.good);
    final reviewed = c.read(appStateProvider).progress.cards[lines[0]]!;
    expect(reviewed.state, CardState.review);
    clock.advance(const Duration(days: 1));
    n.completeEpisode(_cafe, {lines[0]: ReviewRating.hard});
    cards = c.read(appStateProvider).progress.cards;
    expect(cards[lines[0]]!.due, reviewed.due);
  });

  test('reading every reply off the model earns no XP, but its phrases still come back', () async {
    final clock = TestClock();
    final (c, n, lines) = await learner(clock);
    expect(n.completeEpisode(_cafe, {lines[0]: ReviewRating.hard}, silent: true), (xp: 0, newCards: 1));
    expect(c.read(appStateProvider).learner.xpByDay, isEmpty);
    expect(c.read(appStateProvider).streak(clock.now), 0);
    // Played properly afterwards, the first finish is still to earn.
    expect(n.completeEpisode(_cafe, {lines[0]: ReviewRating.hard}).xp, XpAmounts.episodeCompleted);
  });

  test('nothing is earned outside Adventure or for a mission of another course', () async {
    final c = await testContainer();
    addTearDown(c.dispose);
    final classic = c.read(appStateProvider.notifier)..enroll('russian', 'fr');
    expect(classic.completeEpisode(_cafe, {'a:b:c': ReviewRating.good}), (xp: 0, newCards: 0));
    expect(c.read(appStateProvider).learner.xpTotal, 0);
    expect(c.read(appStateProvider).progress.cards, isEmpty);

    final (other, n, lines) = await learner(TestClock());
    expect(n.completeEpisode('es_cafe_order_drink', {lines[0]: ReviewRating.good}), (xp: 0, newCards: 0));
    expect(other.read(appStateProvider).progress.cards, isEmpty);
  });

  test('a device from before: phrases already practised get their review cards once, with no XP for the past', () async {
    final clock = TestClock();
    final before = const LearnerState(activeCourseId: 'russian|fr').copyWith(
      enrollments: [Enrollment(trackId: 'russian', source: 'fr', enrolledAt: DateTime.utc(2026, 11, 1))],
      journeys: {
        'russian|fr': const Journey(
          level: StartingLevel.beginner,
          goal: Goal.everyday,
          support: {'ch:mission:helped', 'beginner/russian-thanks', 'visit/russian/improvised'},
          independent: {'ch:mission:alone'},
          visits: {'episode/$_cafe'},
        ),
      },
    );
    expect(before.practiceCredited, isFalse);
    final prefs = {'langquest.learner.new-v': jsonEncode(before.toJson())};
    final c = await testContainer(prefs: prefs, clock: clock, adventure: true);
    addTearDown(c.dispose);
    final state = c.read(appStateProvider);
    final now = clock.now.toUtc();
    expect(state.learner.practiceCredited, isTrue);
    expect(state.learner.xpTotal, 0);
    expect(state.progress.cards.keys, unorderedEquals(['ch:mission:helped', 'beginner/russian-thanks', 'ch:mission:alone']));
    expect(state.progress.cards['ch:mission:alone']!.due.difference(now), const Duration(minutes: 10));
    expect(state.progress.cards['ch:mission:helped']!.due.difference(now), const Duration(minutes: 1));

    // It is saved, and not done again: a card reviewed since keeps its schedule, a phrase practised since is not
    // swept up by a second pass.
    final saved = c.read(learnerStoreProvider).load();
    expect(saved.practiceCredited, isTrue);
    expect(saved.progressOf('russian|fr').cards, hasLength(3));
    final later = saved.copyWith(journeys: {'russian|fr': saved.journeys['russian|fr']!.observe('ch:mission:later', withoutHelp: false)});
    final next = await testContainer(prefs: {'langquest.learner.new-v': jsonEncode(later.toJson())}, clock: clock, adventure: true);
    addTearDown(next.dispose);
    expect(next.read(appStateProvider).progress.cards, hasLength(3));

    // The Classic edition has no episodes: nothing to catch up, nothing written.
    final classic = await testContainer(prefs: {LearnerStore.key: jsonEncode(before.toJson())});
    addTearDown(classic.dispose);
    expect(classic.read(appStateProvider).progress.cards, isEmpty);
    expect(classic.read(appStateProvider).learner.practiceCredited, isFalse);
  });

  test('phrases practised in episodes open the games, the short beginner phrases included', () async {
    final (c, n, _) = await learner(TestClock());
    expect(c.read(gamePoolProvider), isEmpty);
    expect(c.read(gamesAvailableProvider), isFalse, reason: 'nothing practised yet');

    final course = c.read(appStateProvider).activeCourse!;
    final basics = BeginnerLesson.foundations(course)!;
    n.completeEpisode(Journey.basicsKey, {for (final step in basics.steps) step.model.id: ReviewRating.hard});
    expect([for (final p in c.read(gamePoolProvider)) p.item.text], ['Спасибо!', 'Добрый день!']);
    expect(c.read(gamesAvailableProvider), isFalse, reason: 'two phrases are not a board yet');

    final cafe = BeginnerLesson.of(c.read(learnPlanProvider(_cafe))!)!;
    n.completeEpisode(_cafe, {for (final step in cafe.steps) step.model.id: ReviewRating.hard});
    final pool = c.read(gamePoolProvider);
    expect([for (final p in pool) p.item.id], containsAll(['beginner/russian-thanks', 'beginner/russian-word', 'beginner/russian-order']));
    expect(pool, hasLength(4));
    expect(pool.every((p) => p.item.meaning.isNotEmpty), isTrue);
    expect(c.read(gamesAvailableProvider), isTrue, reason: 'the second episode opens the games');

    // A mission line said in an episode plays too, without the rest of its mission.
    final line = course.missions.firstWhere((m) => m.key == _cafe).learnerExpressions.last;
    expect([for (final p in pool) p.item.id], isNot(contains(line.id)));
    n.completeEpisode(_cafe, {line.id: ReviewRating.good});
    expect([for (final p in c.read(gamePoolProvider)) p.item.id], contains(line.id));
    expect(c.read(gamePoolProvider), hasLength(5));
  });

  test('the short beginner phrases of a course are found by their id, with a meaning and a recording', () async {
    final (c, _, _) = await learner(TestClock());
    final excerpts = c.read(beginnerExcerptsProvider);
    expect(
      excerpts.keys,
      unorderedEquals([
        'beginner/russian-thanks',
        'beginner/russian-word',
        'beginner/russian-order',
        'beginner/russian-tea-word',
        'beginner/russian-tea-order',
        'beginner/russian-price',
      ]),
    );
    for (final phrase in excerpts.values) {
      expect(phrase.plan.meaningOf(phrase.line), isNotEmpty, reason: phrase.line.id);
      expect(BeginnerLesson.assetOf(phrase.line), isNotNull, reason: phrase.line.id);
    }
    expect(excerpts['beginner/russian-thanks']!.line.text, 'Спасибо!');
    expect(excerpts['beginner/russian-order']!.plan.mission.key, _cafe);
  });

  testWidgets('a short beginner phrase comes back in review, shown and played from its own recording', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final clock = TestClock();
    final players = <FakeClipPlayer>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(adventure: true, clock: clock),
          clipPlayerFactoryProvider.overrideWithValue(() {
            final player = FakeClipPlayer(instant: true);
            players.add(player);
            return player;
          }),
        ],
        child: const LangQuestApp(),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    Future<void> frames() async {
      for (var i = 0; i < 11; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(_beginner.visit('first/${Journey.basicsKey}/done'))
      ..completeEpisode(Journey.basicsKey, {'beginner/russian-thanks': ReviewRating.hard});
    clock.advance(const Duration(minutes: 2));
    c.read(appRouterProvider).go('/review');
    await frames();
    expect(find.text('Merci !'), findsOneWidget);
    expect(find.textContaining('Spasibo'), findsNothing, reason: 'the answer is hidden until revealed');
    await t.tap(find.text('Voir la réponse'));
    await frames();
    expect(find.textContaining('Spasibo'), findsOneWidget);
    expect(find.textContaining('Спасибо'), findsOneWidget);
    expect(players.expand((p) => p.played).last, endsWith('beginner/russian-thanks.mp3'));
    await t.tap(find.text('Bien'));
    await frames();
    expect(find.text('Tout est à jour pour aujourd’hui.'), findsOneWidget);
    expect(c.read(appStateProvider).learner.xpTotal, XpAmounts.stepCompleted + XpAmounts.reviewCompleted);
  });
}
