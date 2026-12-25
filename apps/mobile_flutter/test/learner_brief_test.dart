@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/backend/account.dart';
import 'package:langquest_mobile/core/backend/curriculum_ids.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/learning/learner_brief.dart';
import 'package:langquest_mobile/core/services/app_state.dart';

import 'support.dart';

/// An account that counts the syncs it is asked for.
class _CountingAccount extends AccountController {
  var asked = 0;

  @override
  AccountState build() => const AccountState();

  @override
  void scheduleSync() => asked++;
}

/// The learner's own lines of a mission, in scene order.
List<String> _said(Mission mission) => [
  for (final line in mission.expressions)
    if (line.byLearner) line.id,
];

void main() {
  final course = testBundle.course('russian', 'fr')!;
  final cafe = course.missions.firstWhere((m) => m.key == 'russian_cafe_order_drink');
  final greet = course.missions.firstWhere((m) => m.key == 'russian_greet_and_introduce');
  final market = course.missions.firstWhere((m) => m.key == 'russian_market_ask_price');
  Journey path({StartingLevel level = StartingLevel.beginner, Iterable<String> alone = const [], Iterable<String> helped = const []}) =>
      Journey(level: level, goal: Goal.everyday, independent: {...alone}, support: {...helped});

  test('each level of the first screens has the server\'s name for it', () {
    expect([for (final level in StartingLevel.values) serverLevel(level)], ['beginner', 'elementary', 'intermediate', 'advanced']);
    // The API refuses a level it does not know: the names are the contract's (read here when the sources are present).
    final contract = File('../../packages/contracts/src/enums.ts');
    if (contract.existsSync()) {
      final values = RegExp(r"LEARNER_LEVEL_VALUES = \[([^\]]+)\]").firstMatch(contract.readAsStringSync())!.group(1)!;
      final known = [for (final m in RegExp(r"'([a-z_]+)'").allMatches(values)) m.group(1)!];
      expect(known, containsAll([for (final level in StartingLevel.values) serverLevel(level)]));
    }
    expect(LearnerBrief.of(path(level: StartingLevel.conversational), course).level, 'intermediate');
  });

  test('a brief names the lines already said: the scene talked about first, then the most recent', () {
    final (g, c, m) = (_said(greet), _said(cafe), _said(market));
    // Said in this order: two greetings, two café lines, a market line, then the first greeting once more.
    final alone = path(alone: [g[0], g[1], c[0], c[1], m[0]]).observe(g[0], withoutHelp: true);
    final free = LearnerBrief.of(alone, course);
    expect(free.known, [g[0], m[0], c[1], c[0], g[1]].map(expressionServerId));
    expect(free.shaky, isEmpty);
    final atTheCafe = LearnerBrief.of(alone, course, focus: cafe.key);
    expect(atTheCafe.known, [c[1], c[0], g[0], m[0], g[1]].map(expressionServerId));
    // A line said with help is one still being learned; said alone later, it moves over.
    final helped = alone.observe(c[2], withoutHelp: false).observe(g[2], withoutHelp: false);
    expect(LearnerBrief.of(helped, course, focus: cafe.key).shaky, [c[2], g[2]].map(expressionServerId));
    final learned = LearnerBrief.of(helped.observe(c[2], withoutHelp: true), course);
    expect(learned.shaky, [expressionServerId(g[2])]);
    expect(learned.known.first, expressionServerId(c[2]));
  });

  test('only the learner\'s own lines of this course are named, as ids, within what a prompt carries', () {
    final everyLine = [for (final mission in course.missions) ..._said(mission)];
    final characterLine = cafe.expressions.firstWhere((line) => !line.byLearner).id;
    final ukrainian = _said(testBundle.course('ukrainian', 'fr')!.missions.first).first;
    // What is not a learner line of this course was said last: the most recent lines come first, so only the rule keeps it out.
    final brief = LearnerBrief.of(path(alone: [...everyLine, characterLine, ukrainian, 'made:up:id'], helped: [...everyLine.reversed, characterLine, ukrainian]), course);
    expect(brief.known, hasLength(LearnerBrief.maxKnown));
    expect(brief.shaky, hasLength(LearnerBrief.maxShaky));
    expect(brief.known, everyLine.reversed.take(16).map(expressionServerId));
    expect(brief.shaky, everyLine.take(6).map(expressionServerId));
    final uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
    expect([...brief.known, ...brief.shaky].every(uuid.hasMatch), isTrue);
    // Ids only: no wording of a line, and none of the learner's own text, is part of a request.
    expect(jsonEncode(brief.phrases), isNot(contains(RegExp('[а-яё]', caseSensitive: false))));
    expect(brief.phrases, {'known': brief.known, 'shaky': brief.shaky});
    expect(LearnerBrief.of(path(), course).phrases, isNull);
  });

  test('choosing or changing the level asks for a sync, so the account learns it; saying a line does not', () async {
    final account = _CountingAccount();
    final container = ProviderContainer(overrides: [...await testOverrides(adventure: true), accountProvider.overrideWith(() => account)]);
    addTearDown(container.dispose);
    final app = container.read(appStateProvider.notifier)..enroll('russian', 'fr');
    expect(container.read(appStateProvider).brief(), isNull, reason: 'no level chosen yet');
    final enrolled = account.asked;
    app.setJourney(path(level: StartingLevel.basics));
    expect(account.asked, enrolled + 1);
    app.setJourney(container.read(appStateProvider).learner.journey!.observe(_said(greet).first, withoutHelp: true));
    expect(account.asked, enrolled + 1);
    final brief = container.read(appStateProvider).brief(focus: greet.key)!;
    expect(brief.level, 'elementary');
    expect(brief.known, [expressionServerId(_said(greet).first)]);
    app.setJourney(container.read(appStateProvider).learner.journey!.preferences(StartingLevel.expert, Goal.everyday, 10));
    expect(account.asked, enrolled + 2);
    expect(container.read(appStateProvider).brief()!.level, 'advanced');
  });

  test('the Moscow service holds the Russian course\'s lines under the ids a brief sends', () {
    final lines = {
      for (final mission in course.missions)
        for (final line in mission.expressions)
          if (line.byLearner) expressionServerId(line.id): line.text,
    };
    expect(lines.length, greaterThan(150));
    final approved = File('../api/moscow-pilot/phrases.json');
    // Keep Docker builds independent of the Worker sources.
    if (const bool.fromEnvironment('WRITE_MOSCOW_PHRASES')) {
      approved.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(lines)}\n');
    } else if (approved.existsSync()) {
      expect(jsonDecode(approved.readAsStringSync()), lines, reason: 'Rebuild with --dart-define=WRITE_MOSCOW_PHRASES=true');
    }
  });
}
