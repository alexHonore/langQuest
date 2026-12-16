import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../../core/services/learner_store.dart';
import 'neighborhood.dart';

const projectNames = ['Café des étangs', 'Atelier de céramique', 'Radio Iskra'];
const projectZones = [1, 6, 0];
const partners = [Neighbor.dima, Neighbor.yuri, Neighbor.vera];
const projectCost = [380, 650, 1050];
const projectStage = ['Terrain libre', 'Comptoir', 'Boutique', 'Maison de quartier'];
const projectProducts = [
  ['Чай с мятой', 'Кофе с молоком', 'Пирог с вишней'],
  ['Синяя чашка', 'Красная ваза', 'Белая тарелка'],
  ['Прогноз погоды', 'Музыка', 'Новости'],
];
const projectAnswers = [
  ['Thé à la menthe', 'Café au lait', 'Tarte aux cerises'],
  ['Tasse bleue', 'Vase rouge', 'Assiette blanche'],
  ['Météo', 'Musique', 'Actualités'],
];
const perks = ['Écusson renard', 'Écusson baleine', 'Écharpe bleue', 'Casquette du club', 'Sac de voyage', 'Tenue de scène'];
const eventTitles = [
  'Fête du cinéma',
  'Pique-nique au bord de l’eau',
  'Marché gourmand',
  'Concert des balcons',
  'Nuit des étoiles',
  'Chœur de minuit',
  'Carnaval des marionnettes',
  'Fête de la glace',
  'Concert flottant',
];
const eventHosts = [
  Neighbor.misha,
  Neighbor.olga,
  Neighbor.rita,
  Neighbor.pavel,
  Neighbor.inga,
  Neighbor.katya,
  Neighbor.lada,
  Neighbor.polina,
  Neighbor.marina,
];

/// Local, course-scoped game save. No account credentials, recordings or
/// conversation transcripts. A new instance always begins in free roam.
class CityBook {
  CityBook(this.store, {DateTime? today}) : day = (today ?? DateTime.now()).toUtc().millisecondsSinceEpoch ~/ 86400000 {
    try {
      final data = jsonDecode(store.readHistory(key) ?? '{}') as Map;
      int n(String k, [int max = 1000000000, int fallback = 0]) => data[k] is int ? (data[k] as int).clamp(0, max) : fallback;
      Iterable<int> items(String k, int max) => ((data[k] as List?) ?? []).whereType<int>().where((v) => v >= 0 && v <= max);
      void read(String k, Map<int, int> into, int max, int limit) {
        if (data[k] is! Map) return;
        for (final entry in (data[k] as Map).entries) {
          final i = int.tryParse(entry.key.toString());
          if (i != null && i > 0 && i <= max && entry.value is int) into[i] = (entry.value as int).clamp(0, limit);
        }
      }

      balance = n('balance', 100000000, 300);
      xp = n('xp');
      zone = n('zone', 8, 1);
      band = n('band', 4);
      light = n('light', 2);
      weather = n('weather', 2);
      decor = n('decor');
      done.addAll(items('done', 360).where((i) => i > 0));
      collection.addAll(items('items', 5));
      read('paused', paused, 360, 3);
      paused.removeWhere((id, _) => done.contains(id));
      read('friends', friends, 45, 999999);
      read('recall', recall, 360, 3);
      read('due', due, 360, 1000000);
      read('shifts', shifts, 3, 1000000);
      read('stages', stages, 3, 3);
      read('visits', visits, 45, 1000000);
      if (data['memo'] is Map) {
        for (final e in (data['memo'] as Map).entries) {
          if (e.key is String && e.value is String && (e.value as String).length <= 180) memo[e.key] = e.value;
        }
      }
      if (n('week') == week) weekdays.addAll(items('days', 1000000));
      if (n('date') == day) events.addAll(items('events', 8));
      if (n('date') != day && data.isNotEmpty) weather = (day % 5 < 3 ? 0 : day % 5 - 2);
    } on FormatException {
      /* An incomplete local save must not prevent entry. */
    } on TypeError {
      /* Ignore unrecognized fields from other save versions. */
    }
  }
  static const key = 'langquest.moscow.fr-ru.city.v1';
  final LearnerStore store;
  // Keep the single JPEG out of the frequently written progress record.
  Uint8List? get portrait {
    final encoded = store.readHistory('$key.portrait');
    if (encoded == null || encoded.length > 150000) return null;
    try {
      return base64Decode(encoded);
    } on FormatException {
      return null;
    }
  }

  void keepPortrait(Uint8List picture) {
    if (picture.isNotEmpty && picture.length < 110000) unawaited(store.writeHistory('$key.portrait', base64Encode(picture)));
  }

  final int day;
  int get week => (day + 3) ~/ 7;
  int zone = 1, band = 0, weather = 0, light = 0, balance = 300, xp = 0, decor = 0;
  final Set<int> done = {}, collection = {}, events = {}, weekdays = {};
  final Map<int, int> paused = {}, friends = {}, recall = {}, due = {}, shifts = {}, stages = {}, visits = {};
  final Map<String, String> memo = {};
  Adventure? active;
  int step = 0;
  bool replay = false, marker = false, assisted = false;
  bool get atEvent => (zone == day % 9 || zone == (day + 4) % 9 || light == 2 || hasFinal(zone));
  bool hasFinal(int z) => done.contains([129, 129, 129, 129, 193, 233, 273, 313, 353][z]);
  String get rank => xp >= 1500
      ? 'Ambassadeur'
      : xp >= 700
      ? 'Guide local'
      : xp >= 220
      ? 'Habitué'
      : xp >= 60
      ? 'Voisin'
      : 'Visiteur';
  int bond(Neighbor n) => friends[n.slot + 1] ?? 0;
  String friendship(Neighbor n) => bond(n) >= 8
      ? 'Complice'
      : bond(n) >= 4
      ? 'Ami'
      : bond(n) > 0
      ? 'Connaissance'
      : 'À rencontrer';
  String get patch => memo['patch'] ?? '';
  String get animal => memo['animal'] ?? '';
  String get skyName => animal == 'fox' ? 'Лису' : 'Кита';
  List<int> get shops => List.generate(3, (j) => stages[j + 1] ?? 0);
  List<String> get signs => List.generate(3, (j) => memo['name$j'] ?? projectNames[j]);
  int get homeBusiness => projectZones.indexOf(zone);
  int get levelCount => adventures.where((a) => a.band == band && done.contains(a.id)).length;
  Iterable<Adventure> get available => adventures.where((a) => !done.contains(a.id) && !paused.containsKey(a.id) && a != active);
  Iterable<Adventure> get reviews => adventures.where((a) => done.contains(a.id) && (due[a.id] ?? day + 1) <= day);
  List<Adventure> get suggestions {
    final list = available.where((a) => a.band == band).toList();
    int priority(Adventure a) => (a.zone == zone ? 0 : 1000) + (a.arc >= 0 ? 0 : 500) + a.id;
    return list..sort((a, b) => priority(a).compareTo(priority(b)));
  }

  void save() {
    final snapshot = {
      'balance': balance,
      'xp': xp,
      'band': band,
      'zone': zone,
      'weather': weather,
      'light': light,
      'decor': decor,
      'done': done.toList(),
      'items': collection.toList(),
      'memo': memo,
      'events': events.toList(),
      'week': week,
      'days': weekdays.toList(),
      'date': day,
      for (final e in {
        'paused': {...paused, if (active != null && !replay && !done.contains(active!.id)) active!.id: step},
        'due': due,
        'recall': recall,
        'friends': friends,
        'stages': stages,
        'shifts': shifts,
        'visits': visits,
      }.entries)
        e.key: e.value.map((k, v) => MapEntry('$k', v)),
    };
    unawaited(store.writeHistory(key, jsonEncode(snapshot)));
  }

  void pause() {
    if (active != null && !replay && !done.contains(active!.id)) paused[active!.id] = step;
    active = null;
    step = 0;
    marker = false;
    replay = false;
    assisted = false;
    save();
  }

  void start(Adventure a, {bool replaying = false}) {
    if (replaying != done.contains(a.id)) return;
    pause();
    active = a;
    step = paused.remove(a.id) ?? 0;
    replay = replaying;
    assisted = memo['help${a.id}'] == '1';
    save();
  }

  void advance() {
    if (active == null || step >= 3) return;
    step++;
    if (assisted && !replay) memo['help${active!.id}'] = '1';
    save();
  }

  void learn(Adventure a, {required bool independent}) {
    final level = independent ? ((recall[a.id] ?? 0) + 1).clamp(1, 3) : 1;
    recall[a.id] = level;
    due[a.id] = day + const [1, 1, 3, 7][level];
    weekdays.add(day);
    save();
  }

  void earn(Neighbor n, int rubles, {int points = 10}) {
    balance += rubles;
    xp += points;
    weekdays.add(day);
    friends[n.slot + 1] = bond(n) + 1;
    visits[n.slot + 1] = day;
    save();
  }

  void chat(Neighbor n, {String? drink}) {
    if (drink != null) memo['drink'] = drink;
    if (visits[n.slot + 1] != day) earn(n, 10, points: 5);
    save();
  }

  int finish({String? ending}) {
    final a = active;
    if (a == null || step != 3) return 0;
    if (replay || !done.add(a.id)) {
      pause();
      return 0;
    }
    if (ending != null) memo['ending'] = ending;
    if (a.arc >= 0) memo['arc${a.arc}'] = a.title;
    if (a.id == 146) memo['credit'] ??= 'Recette familiale • Rita et ses cousins';
    if (a.id == 280 || a.id == 266) decor++;
    if (a.id == 313) collection.add(3);
    if (a.id == 129) collection.add(5);
    final helped = assisted;
    pause();
    learn(a, independent: !helped);
    earn(a.who, a.reward, points: 30 + 10 * a.band);
    return a.reward;
  }

  bool buy(int cost) {
    if (cost < 0 || balance < cost) return false;
    balance -= cost;
    return true;
  }

  bool build(int j, String name) {
    if (j < 0 || j >= 3 || zone != projectZones[j]) return false;
    final level = shops[j];
    if (level == 3 || ((shifts[j + 1] ?? 0) < level * 2) || !buy(projectCost[level])) return false;
    if (level == 0) memo['name$j'] = name.trim().isEmpty ? projectNames[j] : String.fromCharCodes(name.trim().runes.take(22));
    stages[j + 1] = level + 1;
    earn(partners[j], 0, points: 50);
    return true;
  }

  int order(int j) => ((shifts[j + 1] ?? 0) * 7 + j + day) % 3;
  int serve(int j, int choice) {
    if (j < 0 || j >= 3 || zone != projectZones[j] || shops[j] < 1 || order(j) != choice) return 0;
    shifts[j + 1] = (shifts[j + 1] ?? 0) + 1;
    final profit = 35 + shops[j] * 25;
    earn(partners[j], profit, points: 7);
    return profit;
  }
}
