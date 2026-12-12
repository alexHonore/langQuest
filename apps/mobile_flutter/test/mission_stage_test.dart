// Reads the content bundle from disk (dart:io): VM only.
@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/features/characters/clay_face.dart';
import 'package:langquest_mobile/features/learn/learn_content.dart';
import 'package:langquest_mobile/features/learn/learn_logic.dart';
import 'package:langquest_mobile/features/learn/learn_widgets.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'recording_fakes.dart';
import 'support.dart';

Future<void> settle(WidgetTester t, [int ms = 900]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  const missionKey = 'es_greet_and_introduce';

  testWidgets('the character reacts to each reply, and the microphone waits in the dock under the conversation', (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final semantics = t.ensureSemantics();
    final mission = testBundle.mission(missionKey)!;
    final plan = buildLearnPlan(mission: mission, track: testBundle.track('spanish-spain')!, source: 'en', character: testBundle.characterOf(mission));
    await t.pumpWidget(
      ProviderScope(
        overrides: [...await testOverrides(), takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake()))],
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

    ClayReaction? reaction() {
      final badge = t.widgetList<CharacterBadge>(find.byType(CharacterBadge)).where((b) => b.name == plan.characterName && b.size > 52).single;
      return badge.cue?.reaction;
    }

    final exchange = plan.exchanges.first;
    expect(reaction(), isNull, reason: 'nothing said yet');
    Finder option(int i) => find.descendant(of: find.byKey(const ValueKey('replies')), matching: find.text(exchange.options[i].text));
    final wrong = List.generate(exchange.options.length, (i) => i).firstWhere((i) => i != exchange.answerIndex);

    await t.tap(option(wrong));
    await settle(t);
    expect(reaction(), ClayReaction.puzzled);

    await t.tap(option(exchange.answerIndex));
    await settle(t);
    expect(reaction(), ClayReaction.pleased);

    // Say it: the microphone sits in the dock, not in the scrolling conversation.
    final dock = find.byType(ConversationDock);
    expect(dock, findsOneWidget);
    expect(find.descendant(of: dock, matching: find.bySemanticsLabel('Record yourself')), findsOneWidget);
    expect(find.descendant(of: dock, matching: find.byType(RecordTake)), findsOneWidget);
    semantics.dispose();
  });
}
