// What the learner sees once an episode counts: chips at its end saying what it earned, the streak in Home's header,
// and a review tile there while phrases are due.
@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/learning/srs.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/features/adventure/story_widgets.dart';
import 'package:langquest_mobile/features/review/review_screen.dart';
import 'package:langquest_mobile/l10n/generated/app_localizations.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'support.dart';

const _cafe = 'russian_cafe_order_drink';
final _played = const Journey(level: StartingLevel.beginner, goal: Goal.everyday).visit('first/${Journey.basicsKey}/done').visit('episode/$_cafe');

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  /// The chips as [locale] reads them, or null when they take no room.
  Future<List<String>?> chips(WidgetTester t, EpisodeCredit earned, String locale, {int streak = 0}) async {
    await t.pumpWidget(
      MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(body: EarnedLine(earned, streak: streak)),
        ),
      ),
    );
    await t.pump();
    final found = find.byKey(const ValueKey('episode-earned'));
    if (found.evaluate().isEmpty) return null;
    return [for (final text in t.widgetList<Text>(find.descendant(of: found, matching: find.byType(Text)))) text.data!];
  }

  testWidgets('the end of an episode says what it earned, in French and in English', (t) async {
    expect(await chips(t, (xp: 15, newCards: 2), 'fr'), ['+15 XP', '+2 phrases']);
    expect(await chips(t, (xp: 5, newCards: 1), 'fr'), ['+5 XP', '+1 phrase']);
    expect(await chips(t, (xp: 15, newCards: 2), 'en'), ['+15 XP', '+2 phrases']);
    // A replay the same day that still met a new phrase, and a first finish with nothing new to review.
    expect(await chips(t, (xp: 0, newCards: 1), 'fr'), ['+1 phrase']);
    expect(await chips(t, (xp: 15, newCards: 0), 'fr'), ['+15 XP']);
    // One label for a screen reader, which says in full what a chip shortens.
    expect(find.bySemanticsLabel('+15 XP'), findsOneWidget);
    await chips(t, (xp: 15, newCards: 2), 'fr');
    expect(find.bySemanticsLabel('+15 XP, 2 phrases ajoutées à vos révisions'), findsOneWidget);
    await chips(t, (xp: 15, newCards: 2), 'en');
    expect(find.bySemanticsLabel('+15 XP, 2 phrases added to your reviews'), findsOneWidget);
    // The end of an episode gives the days in a row too.
    expect(await chips(t, (xp: 15, newCards: 2), 'fr', streak: 3), ['+15 XP', '+2 phrases', '3 jours']);
    expect(find.bySemanticsLabel('+15 XP, 2 phrases ajoutées à vos révisions, 3 jours d’affilée'), findsOneWidget);
    expect(await chips(t, (xp: 15, newCards: 0), 'en', streak: 1), ['+15 XP', '1 day']);
  });

  testWidgets('nothing earned takes no room', (t) async {
    expect(await chips(t, (xp: 0, newCards: 0), 'fr'), isNull);
    expect(t.getSize(find.byType(EarnedLine)), Size.zero);
    // A replay that earned nothing does not show the streak alone either.
    expect(await chips(t, (xp: 0, newCards: 0), 'fr', streak: 4), isNull);
  });

  testWidgets('Home shows the streak, and a review tile only while phrases are due', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final clock = TestClock();
    await t.pumpWidget(
      ProviderScope(
        overrides: await testOverrides(adventure: true, clock: clock),
        child: const LangQuestApp(),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    Future<void> frames() async {
      for (var i = 0; i < 11; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    final n = c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(_played);
    c.read(appRouterProvider).go('/');
    await frames();
    final revise = find.byKey(const ValueKey('home-revise'));
    // Nothing practised yet: no streak to show, nothing to review.
    expect(find.bySemanticsLabel('1 jour d’affilée'), findsNothing);
    expect(revise, findsNothing);

    // An episode is finished: the day counts at once; its phrases are not due yet.
    final mission = c.read(appStateProvider).activeCourse!.missions.firstWhere((m) => m.key == _cafe);
    final lines = [for (final e in mission.learnerExpressions.take(2)) e.id];
    n.completeEpisode(_cafe, {lines[0]: ReviewRating.hard, lines[1]: ReviewRating.good});
    await frames();
    expect(find.bySemanticsLabel('1 jour d’affilée'), findsOneWidget);
    expect(revise, findsNothing);

    // Home is left open. A minute later the phrase that needed its model is back; ten minutes later, both.
    clock.advance(const Duration(seconds: 62));
    await t.pump(const Duration(seconds: 62));
    await frames();
    expect(find.bySemanticsLabel('Réviser. 1 à revoir'), findsOneWidget);
    clock.advance(const Duration(minutes: 9));
    await t.pump(const Duration(minutes: 9));
    await frames();
    expect(find.bySemanticsLabel('Réviser. 2 à revoir'), findsOneWidget);
    expect(find.descendant(of: revise, matching: find.text('2 à revoir')), findsOneWidget);

    // The tile opens the review session.
    await t.tap(revise);
    await frames();
    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(find.text('Voir la réponse'), findsOneWidget);
  });
}
