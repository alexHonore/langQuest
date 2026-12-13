import '../../core/content/content_models.dart';
import '../learn/learn_content.dart';
import 'encounter.dart';
import 'reply_match.dart';

/// Only use consecutive turns that actually belong together. Variants are
/// curated, since a shared intent does not guarantee a sensible follow-up.
class EpisodeTurn {
  const EpisodeTurn(this.question, this.model, [this.other, this.leadIn = const []]);
  // Sometimes a partner says several short lines before a reply.
  final List<Expression> leadIn;
  List<Expression> get cues => [...leadIn, ?question];
  final Expression? question;
  final Expression model;
  final Expression? other;
  List<Expression> get replies => [model, ?other];

  Expression? match(String input, {MissionLearnPlan? flexible}) {
    String normalized(String value) => normalizeForCompare(value.replaceAll('’', "'"));
    final typed = normalized(input.trim());
    if (typed.isEmpty) return null;
    final exact = replies.where((line) => [line.text, ?line.romanization].any((text) => normalized(text) == typed)).firstOrNull;
    if (exact != null || flexible == null) return exact;
    return replies.where((line) => acceptsParaphrase(flexible, line, input)).firstOrNull;
  }
}

class Episode {
  const Episode(this.turns, this.visit, {this.farewell = const [], this.excerpt = false});
  final List<Expression> farewell;
  final bool excerpt;

  /// Preserve the complete authored scene for independent speakers. A
  /// character can have two consecutive lines, or let the learner start.
  static Episode _script(MissionLearnPlan plan) {
    final turns = <EpisodeTurn>[];
    final pending = <Expression>[];
    for (final scene in plan.sceneLines) {
      if (!scene.byLearner) {
        pending.add(scene.expression);
        continue;
      }
      final question = pending.isEmpty ? null : pending.removeLast();
      turns.add(EpisodeTurn(question, scene.expression, null, [...pending]));
      pending.clear();
    }
    return Episode(turns, null, farewell: pending);
  }

  List<SceneLine> transcript(MissionLearnPlan plan, List<StoryReply> replies) => [
    for (final (i, reply) in replies.indexed) ...[
      for (final line in turns[i].cues) SceneLine(expression: line, speakerName: plan.characterName),
      SceneLine(expression: reply.line, speakerName: ''),
    ],
    if (replies.length == turns.length)
      for (final line in farewell) SceneLine(expression: line, speakerName: plan.characterName),
  ];
  final List<EpisodeTurn> turns;
  final Visit? visit;

  static Episode? of(MissionLearnPlan plan, {bool complete = false}) {
    if (plan.exchanges.isEmpty) return null;
    final branch = Encounter.of(plan);
    final track = plan.track.id;
    if (branch != null) {
      final last = EpisodeTurn(branch.cue, branch.first, branch.alternate);
      if (branch.visit == Visit.weekend) {
        // Higher levels negotiate a day, an activity and a time. A one-turn
        // invitation is only the short scene.
        return complete ? _script(plan) : Episode([last], branch.visit);
      }
      final slot = branch.visit == Visit.cafe ? 'order' : 'how_much';
      final opening = plan.exchanges.where((e) => e.answer.slotId == slot && e.cue != null).firstOrNull;
      if (opening != null) {
        final variant = branch.visit == Visit.cafe && const ['russian', 'spanish-latin-american', 'chinese-simplified'].contains(track)
            ? plan.phrases.where((e) => e.intentKey == opening.answer.intentKey && e.key == 'request_drink_variant_7').firstOrNull
            : null;
        return Episode([EpisodeTurn(opening.cue, opening.answer, variant), last], branch.visit);
      }
    }
    // The branching scenes above have their own endings. Never follow
    // a different order, declined purchase or invitation with a stock reply.
    if (complete) return _script(plan);
    final dialogue = plan.exchanges;
    final index = dialogue.indexWhere((e) => e.cue != null);
    final start = index < 0 ? 0 : index;
    final first = dialogue[start];
    final second = dialogue.elementAtOrNull(start + 1);
    return Episode(
      [EpisodeTurn(first.cue, first.answer), if (second != null && second.cue != null) EpisodeTurn(second.cue, second.answer)],
      null,
      excerpt: true,
    );
  }
}

/// The focus has to occur in the rendered form. Some courses change the
/// request as well as the noun. Never splice a recording to fake a new line.
typedef WordFocus = ({String native, String? latin, String fr, String en});
WordFocus? focusOf(String track, Expression line) {
  if (line.slotId != 'order' && line.key != 'request_drink_variant_7') return null;
  final other = line.slotId != 'order';
  return switch (track) {
    'russian' =>
      other
          ? (native: 'чёрный чай', latin: 'chyornyy chay', fr: 'un thé noir', en: 'black tea')
          : (native: 'капучино', latin: 'kapuchino', fr: 'un cappuccino', en: 'a cappuccino'),
    'spanish-latin-american' =>
      other
          ? (native: 'Un jugo de naranja', latin: null, fr: 'un jus d’orange', en: 'orange juice')
          : (native: 'un café', latin: null, fr: 'un café', en: 'a coffee'),
    'chinese-simplified' =>
      other ? (native: '美式咖啡', latin: 'měishì kāfēi', fr: 'un americano', en: 'an americano') : (native: '拿铁', latin: 'nátiě', fr: 'un latte', en: 'a latte'),
    'swahili' => (native: 'chai', latin: null, fr: 'un thé', en: 'tea'),
    'lingala' => (native: 'kafe', latin: null, fr: 'un café', en: 'coffee'),
    'arabic-moroccan' => (native: 'القهوة', latin: 'l9ahwa', fr: 'le café', en: 'coffee'),
    'spanish-spain' => (native: 'café con leche', latin: null, fr: 'un café au lait', en: 'coffee with milk'),
    _ => null,
  };
}

enum ReplyMode { independent, helped, typed, local, model, deferred }

typedef StoryReply = ({Expression line, ReplyMode mode});
