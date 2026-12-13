import 'package:flutter/foundation.dart';

import '../../core/content/content_models.dart';
import '../../core/learning/journey.dart';
import '../learn/learn_content.dart';
import '../learn/learn_logic.dart';
import 'beginner_lesson.dart';
import 'encounter.dart';
import 'episode.dart';
import 'scene_words.dart';
import 'word_bank.dart';

/// Select material from precisely the scene about to be played. In particular,
/// the first café order is intentionally shorter than the full dialogue.
enum PracticeScene { foundations, guided, short, full, script, choice }

enum PracticeKind { match, remember, keyword, meaning, build, say, listen }

class PracticeStep {
  const PracticeStep(this.kind, this.key, {this.line, this.words = const [], this.tiles = const [], this.picture});
  final String? picture;
  final PracticeKind kind;
  final String key;
  final Expression? line;
  final List<Expression> words;
  final List<String> tiles;
}

class LessonPractice {
  const LessonPractice(this.steps);
  final List<PracticeStep> steps;

  static LessonPractice planFor(
    MissionLearnPlan plan,
    Journey path,
    SpeakerForm form,
    PracticeScene scene,
    List<SceneWords> decks, {
    BeginnerLesson? foundations,
  }) {
    final steps = <PracticeStep>[];
    final track = plan.track.id;
    final mission = plan.mission;
    final prefix = 'practice/${form.name}';
    final name = scene == PracticeScene.foundations ? Journey.basicsKey : mission.key;
    final current = [
      for (final d in decks.reversed)
        for (var i = 0; i < d.words.length; i++) d.expression(i),
    ];
    final past = <Expression>[];
    // Only draw from decks actually studied on this path, even with a
    // different first goal or a deep link into chapter four.
    for (final id in path.visits.toList().reversed) {
      if (!id.startsWith('words/')) continue;
      final key = id.substring('words/'.length);
      if (decks.any((d) => d.key == key)) continue;
      for (final deck in SceneWords.forScene(track, key, basics: key == Journey.basicsKey, form: form)) {
        for (int i = 0; i < deck.words.length; i++) {
          past.add(deck.expression(i));
        }
      }
      if (past.length >= 4) break;
    }
    final pairs = <Expression>[];
    final left = <String>{}, right = <String>{};
    for (final word in [...current.take(3), ...past, ...current.skip(3)]) {
      final a = normalizeForCompare(practiceText(plan, word));
      final b = normalizeForCompare(plan.shortMeaningOf(word));
      if (a.isEmpty || b.isEmpty || left.contains(a) || right.contains(b)) continue;
      left.add(a);
      right.add(b);
      pairs.add(word);
      if (pairs.length == 4) break;
    }
    if (pairs.length >= 2) {
      final deckKey = decks.last.key;
      steps.add(PracticeStep(PracticeKind.match, '$prefix/match/$deckKey', words: pairs));
      final review = pairs.where(past.contains).firstOrNull ?? pairs.first;
      if (scene != PracticeScene.foundations) {
        steps.add(PracticeStep(PracticeKind.remember, '$prefix/remember/$deckKey', line: review));
      }
    }

    final seen = <String>{};
    final vocabulary = _Glossary(track, form, current);
    void add(Expression? line, {bool partner = false, List<Expression> alternatives = const []}) {
      if (line == null || !seen.add(line.id)) return;
      final id = '$prefix/$name/${line.id}';
      if (partner) {
        steps.add(PracticeStep(PracticeKind.listen, '$id/listen', line: line));
        return;
      }
      // An unfamiliar term from a different deck gets its own spoken
      // card and a mixed pair before it occurs in a longer utterance.
      for (final word in vocabulary.takeNew(line)) {
        final term = SceneWords('focus/${word.idea.name}/${stableHash(word.text)}', [word]).expression(0);
        final other = current
            .where(
              (e) =>
                  plan.shortMeaningOf(e) != plan.shortMeaningOf(term) &&
                  normalizeForCompare(practiceText(plan, e)) != normalizeForCompare(practiceText(plan, term)),
            )
            .firstOrNull;
        steps.add(PracticeStep(PracticeKind.keyword, '$prefix/${term.id}/say', line: term, picture: word.idea.picture));
        if (other != null) steps.add(PracticeStep(PracticeKind.match, '$prefix/${term.id}/match', words: [term, other]));
        current.add(term);
      }
      // Even a new variation on a familiar expression gets a translation
      // and a comprehension check before the first request to speak it.
      steps.add(PracticeStep(PracticeKind.meaning, '$id/meaning', line: line, words: alternatives));
      final tiles = practiceTiles(plan, line, current);
      if (tiles.isNotEmpty) steps.add(PracticeStep(PracticeKind.build, '$id/build', line: line, tiles: tiles));
      steps.add(PracticeStep(PracticeKind.say, '$id/say', line: line));
    }

    switch (scene) {
      case PracticeScene.foundations:
        // Some tracks use a longer greeting in the actual scene.
        for (final first in foundations?.steps.take(2) ?? const <BeginnerStep>[]) {
          final target = first.model;
          if (current.any((e) => normalizeForCompare(e.text) == normalizeForCompare(target.text))) {
            final tiles = practiceTiles(plan, target, current);
            if (tiles.isNotEmpty) steps.add(PracticeStep(PracticeKind.build, '$prefix/$name/${target.id}/build', line: target, tiles: tiles));
          } else {
            add(target);
          }
        }
      case PracticeScene.guided:
        final short = BeginnerLesson.of(plan);
        final tea = track == 'russian' && mission.blueprintKey == 'cafe_order_drink' ? BeginnerLesson.of(plan, tea: true)!.steps.last.model : null;
        for (final step in short?.steps ?? const <BeginnerStep>[]) {
          if (step.task != BeginnerTask.word) add(step.model, alternatives: [?tea]);
        }
        if (tea != null) add(tea, alternatives: [short!.steps.last.model]);
        add(short?.steps.last.cue, partner: true);
        add(short?.steps.last.reply, partner: true);
      case PracticeScene.script:
        for (final line in plan.sceneLines) {
          add(line.expression, partner: !line.byLearner);
        }
      case PracticeScene.choice:
        final encounter = Encounter.of(plan);
        if (encounter != null) {
          add(encounter.cue, partner: true);
          add(encounter.first);
          add(encounter.alternate);
          add(encounter.repeat);
          add(encounter.followUp, partner: true);
        }
      case PracticeScene.short:
      case PracticeScene.full:
        final episode = Episode.of(plan, complete: scene == PracticeScene.full);
        if (episode != null) {
          for (final turn in episode.turns) {
            for (final reply in turn.replies) {
              add(reply);
            }
            for (final cue in turn.cues) {
              add(cue, partner: true);
            }
          }
          for (final line in episode.farewell) {
            add(line, partner: true);
          }
        }
    }
    return LessonPractice(steps);
  }
}

class _Glossary {
  _Glossary(String track, SpeakerForm form, List<Expression> words)
    : unspaced = track.startsWith('chinese-') || track == 'japanese',
      known = words.map((e) => normalizeForCompare(e.text)).toSet(),
      terms = {for (final word in SceneWords.glossary(track, form)) normalizeForCompare(word.text): word};

  final bool unspaced;
  final Set<String> known;
  final Map<String, SceneWord> terms;

  bool _contains(String phrase, String term) => unspaced ? phrase.contains(term) : ' $phrase '.contains(' $term ');

  Iterable<SceneWord> takeNew(Expression line) sync* {
    if (line.personal) return;
    final text = normalizeForCompare(line.text);
    final candidates = terms.keys.where((term) => term != text && term.isNotEmpty && (!unspaced || term.runes.length > 1) && _contains(text, term)).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final term in candidates) {
      if (known.any((k) => _contains(k, term))) continue;
      known.add(term);
      yield terms[term]!;
    }
  }
}

/// Respect native-only for RTL tiles and for unspaced text that we
/// can segment using the picture vocabulary.
String practiceText(MissionLearnPlan plan, Expression line) => plan.script == ScriptDisplay.nativeOnly ? line.text : plan.tileSourceOf(line);

/// Use real boundaries, and preserve fixed chunks such as "por favor".
/// For unspaced scripts prefer known words and punctuation over arbitrary
/// cuts through a name, combining mark or unknown compound.
List<String> practiceTiles(MissionLearnPlan plan, Expression line, List<Expression> known) {
  final text = practiceText(plan, line);
  if (hasPlaceholder(line, text)) return const [];
  var tokens = tileTokens(text);
  final phrases = known.map((w) => practiceText(plan, w)).toList()..sort((a, b) => b.length.compareTo(a.length));
  if (tokens.length == 1 && RegExp(r'[\u3040-\u30ff\u3400-\u9fff\u0e00-\u0e7f]').hasMatch(text)) {
    tokens = [];
    for (final part in text.split(RegExp(r'[，、。？！；,!?]')).where((s) => s.isNotEmpty)) {
      final match = phrases.where((word) => word.isNotEmpty && part.contains(word)).firstOrNull;
      if (match == null) {
        tokens.add(part);
      } else {
        final at = part.indexOf(match);
        if (at > 0) tokens.add(part.substring(0, at));
        tokens.add(match);
        if (at + match.length < part.length) tokens.add(part.substring(at + match.length));
      }
    }
  } else if (tokens.length > 2) {
    for (final phrase in phrases) {
      final parts = tileTokens(phrase);
      if (parts.length < 2 || parts.length >= tokens.length) continue;
      for (int start = 0; start <= tokens.length - parts.length; start++) {
        final range = tokens.sublist(start, start + parts.length);
        if (normalizeForCompare(range.join(' ')) == normalizeForCompare(phrase)) {
          tokens.replaceRange(start, start + parts.length, [range.join(' ')]);
          break;
        }
      }
    }
  }
  if (tokens.length > 6) {
    final width = (tokens.length / 6).ceil();
    tokens = [for (int i = 0; i < tokens.length; i += width) tokens.skip(i).take(width).join(' ')];
  }
  return tokens.map(normalizeForCompare).toSet().length > 1 ? tokens : const [];
}

TilesState shuffledTiles(List<String> answer, String seed) {
  final tiles = TilesState.start(answer, const [], seed);
  if (!listEquals(tiles.bank.map((tile) => tile.text).toList(), answer)) return tiles;
  return TilesState(bank: [...tiles.bank.skip(1), tiles.bank.first], answer: answer);
}
