import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/content/content_models.dart';
import '../../core/services/app_state.dart';
import '../learn/learn_content.dart';
import '../learn/learn_providers.dart';
import 'beginner_lesson.dart';

/// A phrase with the plan of the lesson that teaches it (the plan gives its meaning in the learner's language).
typedef LessonPhrase = ({Expression line, MissionLearnPlan plan});

/// The short phrases the beginner lessons of the active course cut from longer recordings ("Спасибо!", "Капучино,
/// пожалуйста."), by their local id (`beginner/…`). They are what a beginner says first, yet they are not lines of
/// any mission: review and the games find them here. The basics belong to the first mission's lesson.
final beginnerExcerptsProvider = Provider<Map<String, LessonPhrase>>((ref) {
  final course = ref.watch(appStateProvider.select((s) => s.activeCourse));
  if (course == null || course.missions.isEmpty) return const {};
  final found = <String, LessonPhrase>{};
  void add(BeginnerLesson? lesson, MissionLearnPlan plan) {
    for (final step in lesson?.steps ?? const <BeginnerStep>[]) {
      if (BeginnerLesson.assetOf(step.model) == null || plan.meaningOf(step.model).isEmpty) continue;
      found.putIfAbsent(step.model.id, () => (line: step.model, plan: plan));
    }
  }

  if (ref.watch(learnPlanProvider(course.missions.first.key)) case final plan?) add(BeginnerLesson.foundations(course), plan);
  for (final mission in course.missions) {
    if (mission.blueprintKey != 'cafe_order_drink' && mission.blueprintKey != 'market_ask_price') continue;
    final plan = ref.watch(learnPlanProvider(mission.key));
    if (plan == null) continue;
    add(BeginnerLesson.of(plan), plan);
    add(BeginnerLesson.of(plan, tea: true), plan);
  }
  return found;
});

/// The ids of the phrases the learner has practised in the active course's Adventure episodes: each one has a review
/// card, made when its episode ended (`AppStateNotifier.completeEpisode`).
final practisedPhraseIdsProvider = Provider<Set<String>>((ref) => ref.watch(appStateProvider.select((s) => s.progress.cards)).keys.toSet());
