import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/features/adventure/word_bank.dart';

/// Answer from the actual question on screen, regardless of shuffle order.
Future<void> completeWords(WidgetTester t, String key, {bool missFirst = false, bool skipWorkshop = true}) async {
  final words = sceneVocabulary['russian']![key]!;
  const start = ValueKey('practise-words');
  for (final word in words) {
    expect(find.text(word.idea.fr), findsOneWidget);
    expect(find.text(word.latin!), findsOneWidget);
    expect(find.text(word.text), findsOneWidget);
  }
  expect(find.byKey(const ValueKey('round-microphone')), findsNothing);
  await t.tap(find.byKey(start));
  await t.pump();
  final prompts = <(bool, int)>[];
  for (var n = 0; n < words.length * 2 + (missFirst ? 1 : 0); n++) {
    if (n < words.length) {
      expect(find.text('Dites le mot'), findsOneWidget);
      expect(find.text(words[n].latin!), findsOneWidget);
      expect(find.text(words[n].idea.fr), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('practice-no-mic')));
      await t.pump();
    }
    final recall = find.text('Comment le dire ?').evaluate().isNotEmpty;
    final i = words.indexWhere((w) => find.text(recall ? w.idea.fr : w.latin!).evaluate().isNotEmpty);
    expect(i, greaterThanOrEqualTo(0));
    prompts.add((recall, i));
    Finder pick(int index) => find.byKey(ValueKey('word-pick-$index'));
    if (missFirst && n == 0) {
      await t.tap(pick((i + 1) % words.length));
      await t.pump();
      expect(find.text('Réessayez'), findsOneWidget);
    }
    await t.tap(pick(i));
    await t.pump();
    expect(find.text('Compris !'), findsOneWidget);
    for (var tick = 0; tick < 11; tick++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }
  expect(prompts.toSet(), hasLength(words.length * 2));
  if (missFirst) expect(prompts.first, prompts.last);
  if (skipWorkshop) {
    // Exercise the original guided, keyboard, and story paths as explicit
    // skips. The full, uninterrupted path is covered in scene_words_test.
    await t.tap(find.byKey(const ValueKey('skip-workshop')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
  }
  expect(t.takeException(), isNull);
}
