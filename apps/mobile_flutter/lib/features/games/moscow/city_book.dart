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

/// The object a mission adds to the collection, by mission number.
const missionGifts = {313: 3, 129: 5};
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
  CityBook(this.store, {DateTime? today}) {
    updateClock(today ?? DateTime.now());
    // Each field is read on its own. One field of the wrong kind used to
    // stop the reading there: the missions, friends and phrases after it
    // came back empty, and the next save wrote that over the record.
    Map data = const {};
    final stored = store.readHistory(key);
    try {
      final decoded = jsonDecode(stored ?? '{}');
      if (decoded is Map) data = decoded;
    } on FormatException {
      /* An incomplete local save must not prevent entry. */
    }
    // Entry goes on with a new city, and what could not be read is kept
    // aside rather than written over.
    if (stored != null && data.isEmpty && stored.trim() != '{}') unawaited(store.writeHistory('$key.bak', stored));
    int n(String k, [int max = 1000000000, int fallback = 0]) => data[k] is int ? (data[k] as int).clamp(0, max) : fallback;
    Iterable<int> items(String k, int max) => (data[k] is List ? data[k] as List : const []).whereType<int>().where((v) => v >= 0 && v <= max);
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
    savings = n('savings');
    read('jobs', jobs, 5, 1000000);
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
    _progress();
    if (placeLock(zone) != null) zone = 1;
  }
  static const key = 'langquest.moscow.fr-ru.city.v1';

  /// Forgets the city on this device: progress, souvenirs and the photo.
  /// The game's own settings (voice, level, look) stay.
  static Future<void> reset(LearnerStore store) async {
    for (final name in [key, '$key.portrait', '$key.bak']) {
      await store.clearHistory(name);
    }
  }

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

  // Moscow observes UTC+3 year-round. The local forecast is shared by all
  // districts for four hours and never needs a network call.
  int day = -1, light = 0, weather = 0;
  void updateClock(DateTime utc) {
    final time = utc.toUtc().add(const Duration(hours: 3));
    final next = time.millisecondsSinceEpoch ~/ 86400000;
    if (next != day) {
      if (week != (next + 3) ~/ 7) weekdays.clear();
      events.clear();
      day = next;
    }
    final h = time.hour;
    light = h < 6 || h >= 21
        ? 2
        : h >= 18
        ? 1
        : 0;
    final wet = ((day * 31 + h ~/ 4 * 7) % 17) < 5;
    weather = !wet ? 0 : (time.month <= 3 || time.month >= 11 ? 2 : 1);
  }

  int? get surprise => int.tryParse(memo['surprise'] ?? '');
  bool invite(int index) {
    if (surprise != null || memo['lastInvite'] == '$day') return false;
    memo['surprise'] = '$index';
    memo['lastEncounter'] = '$index';
    memo['lastInvite'] = '$day';
    save();
    return true;
  }

  void closeInvite({required bool solved}) {
    if (memo.remove('surprise') == null) return;
    if (solved) {
      balance += 45;
      xp += 15;
      weekdays.add(day);
    }
    save();
  }

  bool finishJob(int i) {
    if (zone != 5 || i < 0 || i > band || jobs[i + 1] == day) return false;
    jobs[i + 1] = day;
    balance += pay(i);
    xp += 15;
    weekdays.add(day);
    save();
    return true;
  }

  int pay(int i) => 65 + i * 35;
  bool purchase(StreetShop vendor, int i) {
    if (zone != vendor.zone || vendors[i] != vendor || collection.contains(i) || !buy(prices[i])) return false;
    collection.add(i);
    save();
    return true;
  }

  int savings = 0;
  final jobs = <int, int>{};
  bool transfer(int amount) {
    if (zone != 0 || amount == 0 || amount > balance || -amount > savings) return false;
    balance -= amount;
    savings += amount;
    save();
    return true;
  }

  int get week => (day + 3) ~/ 7;
  int zone = 1, _band = 0, balance = 300, xp = 0, decor = 0;
  final Set<int> done = {}, collection = {}, events = {}, weekdays = {};
  final Map<int, int> paused = {}, friends = {}, recall = {}, due = {}, shifts = {}, stages = {}, visits = {};
  final Map<String, String> memo = {};
  Adventure? active;
  int step = 0;
  bool replay = false, assisted = false;
  bool get atEvent => festival(zone);
  bool festival(int z) => z == day % 9 || z == (day + 4) % 9 || light == 2 || hasFinal(z);

  /// Festivals joined on any day, for the album. [events] only holds today's
  /// and is emptied at midnight, so the « souvenir » went with it.
  Set<int> get parties => {
    for (final s in (memo['parties'] ?? '').split(','))
      if (int.tryParse(s) case final z? when z >= 0 && z < eventHosts.length) z,
  };

  /// Joins the festival of district [z], once a day.
  bool join(int z) {
    if (!festival(z) || !events.add(z)) return false;
    memo['parties'] = ({...parties, z}.toList()..sort()).join(',');
    return true;
  }

  /// Whether [n] still has today's gift to give, and takes it. One a day
  /// from each resident: it used to be paid again every time the choice
  /// changed, without limit. [kind] keeps a first-time reward (a finished
  /// embroidery, the night postcard) apart from the daily choice.
  bool gift(Neighbor n, [String kind = 'gift']) {
    final stamp = '$kind${n.slot}';
    if (memo[stamp] == '$day') return false;
    memo[stamp] = '$day';
    return true;
  }

  bool gifted(Neighbor n, [String kind = 'gift']) => memo['$kind${n.slot}'] == '$day';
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
  int get band => _band;
  static const threshold = 8;
  final _known = <Neighbor>{};
  final _visited = <int>{};
  void _progress() {
    _counts.fillRange(0, _counts.length, 0);
    for (final id in done) {
      final a = adventures[id - 1];
      _counts[a.band]++;
      _known.add(a.who);
      _visited.add(a.zone);
    }
    while (_band < bands.length - 1 && _counts[_band] >= threshold) {
      _band++;
    }
  }

  String get progress => band == bands.length - 1 ? 'C1 · $levelCount sur 72' : '${bands[band]} · $levelCount/$threshold vers ${bands[band + 1]}';
  bool known(Neighbor n) => _known.contains(n);

  String? placeLock(int z) {
    // Existing saves can always finish an accepted story and visit owned shops.
    if (_visited.contains(z) || active?.zone == z || paused.keys.any((id) => adventures[id - 1].zone == z) || (z == 6 && shops[1] > 0)) return null;
    return switch (z) {
      3 when done.isEmpty => 'Terminez une première mission.',
      4 when done.length < 3 => 'Terminez 3 missions (${done.length}/3).',
      6 when band < 1 && !done.contains(17) => 'Terminez « ${adventures[16].title} » ou atteignez A2.',
      7 when band < 1 => 'Atteignez le niveau A2.',
      8 when band < 2 && !done.contains(169) => 'Terminez « ${adventures[168].title} » ou atteignez B1.',
      _ => null,
    };
  }

  String? doorLock(int z) => switch (z) {
    0 when !done.contains(1) && band < 1 => 'Terminez « ${adventures.first.title} » ou atteignez A2.',
    4 when !done.contains(161) && band < 1 => 'Terminez « ${adventures[160].title} » ou atteignez A2.',
    8 when band < 2 => 'Atteignez le niveau B1.',
    _ => null,
  };
  String? missionLock(Adventure a) {
    if (done.contains(a.id) || paused.containsKey(a.id) || active == a) return null;
    if (a.arc >= 0 && a.episode > 1) {
      final prev = adventures.firstWhere((m) => m.arc == a.arc && m.episode == a.episode - 1);
      if (!done.contains(prev.id)) return 'Terminez « ${prev.title} » (ép. ${prev.episode}).';
    }
    if (a.band > band) return 'Niveau ${bands[a.band]} requis · $progress';
    return placeLock(a.zone);
  }

  final _counts = List.filled(bands.length, 0);
  int get levelCount => _counts[band];
  Iterable<Adventure> get available => adventures.where((a) => !done.contains(a.id) && !paused.containsKey(a.id) && a != active && missionLock(a) == null);

  /// Finished phrases to recall, the longest overdue first. In catalogue
  /// order the same four were offered every day and the others never were.
  List<Adventure> get reviews {
    final list = adventures.where((a) => done.contains(a.id) && (due[a.id] ?? day + 1) <= day).toList();
    return list..sort((a, b) => due[a.id] == due[b.id] ? a.id.compareTo(b.id) : (due[a.id] ?? 0).compareTo(due[b.id] ?? 0));
  }

  /// How well a finished phrase is known, for the album.
  String mastery(int id) => switch (recall[id] ?? 0) {
    3 => 'Réutilisée',
    2 => 'En autonomie',
    _ => memo['help$id'] == '1' ? 'Avec aide' : 'Découverte',
  };
  List<Adventure> get suggestions {
    final list = available.where((a) => a.band == band).toList();
    int priority(Adventure a) => (a.zone == zone ? 0 : 1000) + (a.arc >= 0 ? 0 : 500) + a.id;
    return list..sort((a, b) => priority(a).compareTo(priority(b)));
  }

  void save() => unawaited(checkpoint());

  Future<bool> checkpoint() {
    final snapshot = {
      'balance': balance,
      'xp': xp,
      'savings': savings,
      'zone': zone,
      'decor': decor,
      'done': done.toList(),
      'items': collection.toList(),
      'memo': memo,
      'events': events.toList(),
      'week': week,
      'days': weekdays.toList(),
      'date': day,
      for (final e in {
        'jobs': jobs,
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
    return store.writeHistory(key, jsonEncode(snapshot));
  }

  void pause() {
    if (active != null && !replay && !done.contains(active!.id)) paused[active!.id] = step;
    active = null;
    step = 0;
    replay = false;
    assisted = false;
    save();
  }

  void start(Adventure a, {bool replaying = false}) {
    if (missionLock(a) != null || replaying != done.contains(a.id)) return;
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

  /// Plans the next recall of a finished phrase: 1, 3 then 7 days apart.
  /// Without help it moves one step on. With help it keeps its step: it
  /// used to fall back to « tomorrow » from any step, and the word tiles a
  /// review opens on always counted as help.
  void learn(Adventure a, {required bool independent}) {
    final known = recall[a.id] ?? 0;
    final level = (independent ? known + 1 : known).clamp(1, 3);
    recall[a.id] = level;
    if (independent) {
      memo.remove('help${a.id}');
    } else {
      memo['help${a.id}'] = '1';
    }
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
    _progress();
    if (ending != null) memo['ending'] = ending;
    if (a.arc >= 0) memo['arc${a.arc}'] = a.title;
    if (a.id == 146) memo['credit'] ??= 'Recette familiale • Rita et ses cousins';
    if (a.id == 280 || a.id == 266) decor++;
    // The object this story gives. Bought before? Its price comes back.
    if (missionGifts[a.id] case final item?) {
      if (!collection.add(item)) balance += prices[item];
    }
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
