import '../content/content_bundle.dart';
import '../content/content_models.dart';

enum StartingLevel { beginner, basics, conversational, expert }

enum Goal { everyday, people, travel }

/// Local only. Placement changes the suggested route, never XP or completed work.
class Journey {
  const Journey({required this.level, required this.goal, this.minutes = 10, this.support = const {}, this.independent = const {}, this.visits = const {}});

  final StartingLevel level;
  final Goal goal;
  final int minutes;
  // Expression ids only. No audio, transcript or personal text is persisted here.
  final Set<String> support;
  final Set<String> independent;
  final Set<String> visits;

  int get episodesPractised => visits.where((v) => v.startsWith('episode/')).length;
  int get guidedCount => visits.where((v) => v.startsWith('first/') && v.endsWith('/done') && v != 'first/$basicsKey/done').length;
  bool get isBeginner => level == StartingLevel.beginner;
  static const basicsKey = 'foundations';
  bool get needsBasics => isBeginner && !visits.contains('first/$basicsKey/done');
  bool get showModel => switch (level) {
    StartingLevel.beginner => episodesPractised < 6 || independent.length < 3,
    StartingLevel.basics => episodesPractised < 3,
    _ => false,
  };
  bool get directConversation => level == StartingLevel.expert;
  bool started(String key) => !visits.contains('first/$key/done') && visits.any((v) => v.startsWith('first/$key/'));

  bool guidedOpening(Mission mission) =>
      isBeginner &&
      (guidedCount < 3 ||
          started(mission.key) ||
          const {'cafe_order_drink', 'market_ask_price', 'greet_and_introduce', 'ask_directions'}.contains(mission.blueprintKey) ||
          visits.contains('first/${mission.key}/done'));

  Journey preferences(StartingLevel level, Goal goal, int minutes) =>
      Journey(level: level, goal: goal, minutes: minutes, support: support, independent: independent, visits: visits);

  Journey visit(String key) => Journey(level: level, goal: goal, minutes: minutes, support: support, independent: independent, visits: {...visits, key});

  /// A local self-check can retire a review prompt. Only the speech service
  /// can add to the separate set of understood replies.
  Journey selfCheck(String id, {required bool matched}) {
    final weak = {...support}..remove(id);
    if (!matched) weak.add(id);
    return Journey(level: level, goal: goal, minutes: minutes, independent: matched ? independent : ({...independent}..remove(id)), support: weak, visits: {...visits, 'self/$id'});
  }

  Journey observe(String id, {required bool withoutHelp}) {
    final weak = {...support}..remove(id);
    final known = {...independent}..remove(id);
    (withoutHelp ? known : weak).add(id);
    return Journey(level: level, goal: goal, minutes: minutes, visits: visits, support: weak, independent: known);
  }

  /// The same idea, already produced without choices in two different settings.
  bool fadeHelp(Course course, Expression line) {
    if (support.contains(line.id)) return false;
    if (level.index >= StartingLevel.conversational.index) return true;
    if (independent.isEmpty) return false;
    return course.missions.where((m) => m.expressions.any((e) => e.intentKey == line.intentKey && independent.contains(e.id))).length >= 2;
  }

  static const milestones = ['greet_and_introduce', 'market_ask_price', 'make_weekend_plans', 'lost_luggage', 'friendly_debate'];

  static const _stops = {
    Goal.everyday: [
      ['cafe_order_drink', 'market_ask_price', 'greet_and_introduce'],
      ['market_ask_price', 'cafe_order_drink', 'restaurant_order_meal'],
      ['make_weekend_plans', 'return_an_item', 'ask_for_advice'],
      ['friendly_debate', 'tell_a_story', 'rent_a_flat'],
    ],
    Goal.people: [
      ['greet_and_introduce', 'meet_neighbour', 'buy_ice_cream'],
      ['meet_neighbour', 'talk_about_family', 'make_weekend_plans'],
      ['talk_about_work', 'make_weekend_plans', 'join_a_club'],
      ['tell_a_story', 'friendly_debate', 'ask_for_advice'],
    ],
    Goal.travel: [
      ['ask_directions', 'cafe_order_drink', 'take_taxi'],
      ['take_taxi', 'buy_train_ticket', 'restaurant_order_meal'],
      ['buy_train_ticket', 'emergency_ask_help', 'lost_luggage'],
      ['lost_luggage', 'rent_a_flat', 'friendly_debate'],
    ],
  };

  List<Mission> itinerary(Course course) {
    final all = course.missions;
    final first = _stops[goal]![level.index];
    final order = [for (final key in first) ...all.where((m) => m.blueprintKey == key)];
    final start = switch (level) {
      StartingLevel.beginner => 0,
      StartingLevel.basics => 1,
      StartingLevel.conversational => 2,
      StartingLevel.expert => 3,
    };
    for (final chapter in course.chapters.skip(start).followedBy(course.chapters.take(start))) {
      order.addAll(chapter.missions.where((m) => !first.contains(m.blueprintKey)));
    }
    return order;
  }

  Map<String, Object> toJson() => {
    'level': level.name,
    'goal': goal.name,
    'minutes': minutes,
    'support': support.toList(),
    'independent': independent.toList(),
    'visits': visits.toList(),
  };

  factory Journey.fromJson(Map data) {
    Set<String> ids(String key) => data[key] is List ? (data[key] as List).whereType<String>().toSet() : {};
    return Journey(
      level: StartingLevel.values.where((l) => l.name == data['level']).firstOrNull ?? StartingLevel.beginner,
      goal: Goal.values.where((g) => g.name == data['goal']).firstOrNull ?? Goal.everyday,
      minutes: const [5, 10, 15].where((m) => m == data['minutes']).firstOrNull ?? 10,
      support: ids('support'),
      independent: ids('independent'),
      visits: ids('visits'),
    );
  }
}
