import '../backend/curriculum_ids.dart';
import '../content/content_bundle.dart';
import 'journey.dart';

/// The server's name (`LearnerLevel` in the API contracts) for each of the four levels of the first screens.
String serverLevel(StartingLevel level) => switch (level) {
  StartingLevel.beginner => 'beginner',
  StartingLevel.basics => 'elementary',
  StartingLevel.conversational => 'intermediate',
  StartingLevel.expert => 'advanced',
};

/// What a conversation partner is told about this learner (MASTER_SPEC §3.2, "level-aware AI partner"): the level
/// they chose, and the course lines they have already said.
///
/// Lines travel as ids of the published course, never as text: each server reads the wording from its own copy of
/// the course, so nothing typed or said on a device can reach a prompt this way. No audio, transcript or personal
/// text is part of it.
class LearnerBrief {
  const LearnerBrief({required this.level, this.known = const [], this.shaky = const []});

  /// [focus]: the scene the conversation is about (a mission key). Its lines come first, then the lines said most
  /// recently: the partner gets the ones it can use, within what a prompt may carry.
  factory LearnerBrief.of(Journey path, Course course, {String? focus}) {
    final spoken = <String>{}, first = <String>{};
    for (final mission in course.missions) {
      for (final line in mission.expressions) {
        if (!line.byLearner) continue;
        spoken.add(line.id);
        if (mission.key == focus) first.add(line.id);
      }
    }
    // The journey keeps each set in the order its lines were last said.
    List<String> pick(Set<String> said, int most) {
      final recent = said.where(spoken.contains).toList().reversed.toList();
      return [...recent.where(first.contains), ...recent.where((id) => !first.contains(id))].take(most).map(expressionServerId).toList();
    }

    return LearnerBrief(level: serverLevel(path.level), known: pick(path.independent, maxKnown), shaky: pick(path.support, maxShaky));
  }

  /// The most lines one prompt carries (`LEARNER_PHRASE_LIMITS` in the API contracts; a longer list is refused).
  static const maxKnown = 16;
  static const maxShaky = 6;

  /// The level as the servers name it ([serverLevel]).
  final String level;

  /// Server ids of the lines said alone and understood, the most useful first.
  final List<String> known;

  /// Server ids of the lines said with help: still being learned.
  final List<String> shaky;

  /// The body field of a call request (`learnerPhrases`); null when no line has been said yet.
  Map<String, Object>? get phrases => known.isEmpty && shaky.isEmpty ? null : {'known': known, 'shaky': shaky};
}
