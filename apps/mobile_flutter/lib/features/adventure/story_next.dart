import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/content/content_bundle.dart' show Course;
import '../../core/content/content_models.dart';
import '../../core/learning/journey.dart';
import '../../core/services/app_state.dart';
import '../learn/learn_content.dart';
import '../learn/learn_providers.dart';
import 'beginner_lesson.dart';
import 'episode.dart';

/// How many conversations are held before an earlier one comes back to be said from memory.
const memoryPace = 2;

/// Where an Adventure learner stands in the story: the episode Home's one button opens, and what is worth saying
/// again. Home and the pathway read the same answer, so the two never disagree about what comes next.
class StoryNext {
  const StoryNext({
    required this.path,
    required this.missions,
    required this.seen,
    required this.episode,
    required this.reached,
    required this.plan,
    required this.weak,
    required this.foundations,
    required this.basics,
    required this.basicsWeak,
    required this.guided,
    required this.inProgress,
    required this.complete,
    this.talk = false,
    this.again = false,
  });

  final Journey path;

  /// The learner's route through the course, in order.
  final List<Mission> missions;

  /// The episodes already played, by mission key.
  final Set<String> seen;

  /// The episode to open now, and its plan (null while its content is not there).
  final Mission episode;
  final MissionLearnPlan? plan;

  /// The scene the route has reached. It is [episode], except while an earlier conversation comes back ([again]):
  /// the route still stands at the scene that follows.
  final Mission reached;

  /// The scenes holding a phrase that needed help: worth saying again. The scene whose conversation is the step to
  /// open now is left out: it is said again there first.
  final Set<String> weak;

  /// "Hello" and "thank you", for a course that teaches them before the first scene.
  final BeginnerLesson? foundations;

  /// The learner has not finished the basics: they come before any scene.
  final bool basics;

  /// One of the basics needed help.
  final bool basicsWeak;
  final bool guided, inProgress;

  /// Independent speakers play the whole authored scene.
  final bool complete;

  /// [episode]'s short scene is played and its whole conversation is not held yet: that conversation is the step to
  /// open now, before the next scene.
  final bool talk;

  /// [episode]'s conversation was held some scenes ago and comes back now, to be said from memory. The learner can
  /// pass on it: the next scene is then the step to open.
  final bool again;

  bool get hasBasics => foundations != null;

  /// Nothing has been opened yet: the learner starts, rather than continues.
  bool get fresh => seen.isEmpty && !inProgress && (basics || !hasBasics);

  String get introductory => '/episode/${episode.key}?basics=1';

  /// Home's one button.
  String get launch => basics
      ? introductory
      : talk || again
      ? conversationOf(episode)
      : routeOf(episode, plan);

  /// The scene's whole conversation with its character: the step that follows the short scene. Once held, the same
  /// way in asks every reply from memory.
  String conversationOf(Mission mission) => '/episode/${mission.key}?full=1';

  /// An episode of the route, as a scene to play or play again.
  String routeOf(Mission mission, MissionLearnPlan? plan) =>
      (plan?.exchanges.isEmpty ?? true) ? '/learn/${mission.key}/scene' : '/episode/${mission.key}';

  /// The same scene with the lines heard before they are read; null where it is played step by step anyway, or
  /// where the learner has nothing to say.
  String? byEar(Mission mission, MissionLearnPlan? plan) =>
      (plan?.exchanges.isEmpty ?? true) || mission.learnerExpressions.isEmpty || path.guidedOpening(mission)
      ? null
      : '/episode/${mission.key}?ear=1';

  /// The scene's whole conversation, stop by stop.
  String whole(Mission mission) => '/path/${mission.key}';

  /// How many phrases the learner says in the episode to open now; null when its content cannot tell.
  int? get phrases {
    final plan = this.plan;
    if (basics) return foundations?.steps.map((s) => s.model.id).toSet().length;
    if (plan == null) return null;
    if (talk || again) return Episode.of(plan, complete: true)?.turns.length;
    if (guided) {
      final lesson = BeginnerLesson.of(plan);
      if (lesson != null) return lesson.steps.map((s) => s.model.id).toSet().length;
    }
    final count = Episode.of(plan, complete: complete)?.turns.length ?? plan.phrases.length;
    return count > 0 ? count : null;
  }
}

/// The whole conversation of [plan]'s scene, where it is a step of its own for this learner: it follows the short
/// scene and has more to say than it. Null for an independent speaker, whose scene already is the whole
/// conversation, and where the short scene leaves nothing out.
Episode? conversationAfter(MissionLearnPlan plan, Journey path) {
  if (path.level.index >= StartingLevel.conversational.index) return null;
  final whole = Episode.of(plan, complete: true);
  if (whole == null) return null;
  // A step-by-step first lesson teaches a phrase or two: the conversation is always more than that.
  if (path.guidedOpening(plan.mission) && BeginnerLesson.of(plan) != null) return whole;
  final short = Episode.of(plan);
  return short == null || whole.turns.length > short.turns.length ? whole : null;
}

/// [StoryNext] for [course], or null for a learner who has not chosen a route yet (or a course with no missions).
StoryNext? storyNext(WidgetRef ref, AppState app, Course course) {
  final path = app.learner.journey;
  if (!app.learner.adventure || path == null || course.missions.isEmpty) return null;
  final missions = path.itinerary(course);
  if (missions.isEmpty) return null;
  final played = [
    for (final v in path.visits)
      if (v.startsWith('episode/')) v.substring(8),
  ];
  final seen = played.toSet();
  final upcoming = missions.where((m) => !seen.contains(m.key) && !app.progress.isMissionCompleted(m.key)).firstOrNull;
  // A returning beginner can have visits from the previous, harder route.
  // Lead from the basics into the chosen scene even if they tried it then.
  final foundations = path.isBeginner ? BeginnerLesson.foundations(course) : null;
  final basics = foundations != null && path.needsBasics;
  // A short scene is followed by its whole conversation. Only the scene played last asks for it, so that a learner
  // who played many scenes before conversations joined the route is not sent back to the first of them; once every
  // scene is played, the conversations still to hold come one by one, in the order of the route.
  bool unheld(Mission mission) {
    if (!seen.contains(mission.key) || path.talked(mission.key)) return false;
    final scene = ref.watch(learnPlanProvider(mission.key));
    return scene != null && conversationAfter(scene, path) != null;
  }

  // The conversations held, oldest first, and how many of them since one last came back from memory or was passed.
  final held = <String>[];
  var since = 0;
  for (final visit in path.visits) {
    if (visit.startsWith('talk/')) {
      held.add(visit.substring(5));
      since++;
    } else if (visit.startsWith('again/') || visit.startsWith('skip/')) {
      since = 0;
    }
  }
  // The conversation just held, with nothing since, is too fresh to be a test of memory.
  final fresh = since > 0 ? held.last : null;
  // The oldest conversation worth saying again: held, never brought back, with a reply the learner has not yet said
  // alone and been understood.
  Mission? earlier() {
    for (final key in held) {
      if (key == fresh || path.revisited(key)) continue;
      final mission = missions.where((m) => m.key == key).firstOrNull;
      final scene = mission == null ? null : ref.watch(learnPlanProvider(key));
      final whole = scene == null ? null : conversationAfter(scene, path);
      if (whole != null && !whole.turns.every((turn) => turn.replies.any((line) => path.independent.contains(line.id)))) return mission;
    }
    return null;
  }

  final latest = played.isEmpty ? null : missions.where((m) => m.key == played.last).firstOrNull;
  // What comes before a new scene: the conversation of the scene played last, then, every [memoryPace]
  // conversations, an earlier one to say again. At the end of the route, what is left of both comes one by one.
  ({Mission mission, bool again})? between() {
    if (basics) return null;
    if (latest != null && unheld(latest)) return (mission: latest, again: false);
    if (since >= memoryPace) {
      if (earlier() case final back?) return (mission: back, again: true);
    }
    if (upcoming != null) return null;
    if (missions.where(unheld).firstOrNull case final left?) return (mission: left, again: false);
    if (earlier() case final back?) return (mission: back, again: true);
    return null;
  }

  final step = between();
  final reached = basics ? missions.first : upcoming ?? app.nextMission(course) ?? missions.first;
  final again = step?.again ?? false;
  final talk = step != null && !again;
  final episode = step?.mission ?? reached;
  final guided = step == null && path.guidedOpening(episode);
  // Short beginner excerpts have their own ids, outside the mission's
  // full expressions. They count as that scene's phrases, too.
  bool needsPractice(BeginnerLesson? lesson) => lesson?.steps.any((s) => path.support.contains(s.model.id)) ?? false;
  bool needsReview(Mission mission) {
    if (mission.expressions.any((e) => path.support.contains(e.id))) return true;
    if (!path.isBeginner || !const {'cafe_order_drink', 'market_ask_price'}.contains(mission.blueprintKey)) return false;
    final guide = ref.watch(learnPlanProvider(mission.key));
    return guide != null && (needsPractice(BeginnerLesson.of(guide)) || needsPractice(BeginnerLesson.of(guide, tea: true)));
  }

  return StoryNext(
    path: path,
    missions: missions,
    seen: seen,
    episode: episode,
    reached: again ? reached : episode,
    plan: ref.watch(learnPlanProvider(episode.key)),
    weak: path.support.isEmpty
        ? const {}
        : {
            for (final m in missions.where(needsReview))
              if (step == null || m.key != episode.key) m.key,
          },
    foundations: foundations,
    basics: basics,
    basicsWeak: needsPractice(foundations),
    guided: guided,
    inProgress: basics ? path.started(Journey.basicsKey) : guided && path.started(episode.key),
    complete: path.level.index >= StartingLevel.conversational.index,
    talk: talk,
    again: again,
  );
}
