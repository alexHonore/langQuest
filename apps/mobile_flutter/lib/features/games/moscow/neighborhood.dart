import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../core/content/content_bundle.dart';
import 'preferences.dart';
import 'furnishings.dart';
import 'script.dart';
part 'catalogue.dart';
part 'city.dart';

bool canVisitMoscow(Course? course) => course?.track.id == 'russian' && course?.source == 'fr';

enum Neighbor {
  olga("Olga", 5, "Au parc", "greet_and_introduce"),
  dima("Dima", 6, "Au café", "cafe_order_drink"),
  valentina("Valentina", 10, "Au marché", "market_ask_price"),
  dmitri("Dmitri", 2, "Dans la rue", "ask_directions"),
  lev("Lev", 0),
  timur("Timur", 1),
  vera("Vera", 3),
  misha("Misha", 4),
  alina("Alina", 7),
  boris("Boris", 8),
  sonya("Sonya", 9),
  rita("Rita", 11),
  karim("Karim", 12),
  nina("Nina", 13),
  oleg("Oleg", 14),
  zoya("Zoya", 15),
  anya("Anya", 16),
  sasha("Sasha", 17),
  lidia("Lidia", 18),
  pavel("Pavel", 19),
  inga("Inga", 20),
  ruslan("Ruslan", 21),
  lena("Lena", 22),
  felix("Felix", 23),
  maya("Maya", 24),
  katya("Katya", 25),
  artem("Artem", 26),
  bella("Bella", 27),
  farid("Farid", 28),
  viktor("Viktor", 29),
  lada("Lada", 30),
  yuri("Yuri", 31),
  aida("Aida", 32),
  kolya("Kolya", 33),
  dina("Dina", 34),
  polina("Polina", 35),
  denis("Denis", 36),
  nadia("Nadia", 37),
  arsen("Arsen", 38),
  eva("Eva", 39),
  marina("Marina", 40),
  ilya("Ilya", 41),
  roza("Roza", 42),
  grisha("Grisha", 43),
  tanya("Tanya", 44);

  const Neighbor(this.label, this.slot, [this.place = '', this.lesson = '']);
  final String label, place, lesson;
  final int slot;
  int get district => slot ~/ 5;
  Resident get profile => residents[slot];
}

/// World positions use metres, with Offset.dy along the promenade (Z).
const cafe = Rect.fromLTRB(-8, 6, -2, 14);
// Where a body stops at the café: its walls and plinth are drawn up to half
// a metre outside [cafe], which is the room itself.
const cafeWalls = Rect.fromLTRB(-8.3, 5.35, -1.2, 14.7);
const pond = Rect.fromLTRB(3.6, 8, 8.2, 17);
const stall = Rect.fromLTRB(2.65, 4.9, 5.35, 6.65);
const metro = Rect.fromLTRB(-2, 19, 1.6, 22);
const benches = [Offset(3.1, 1.9), Offset(2.85, 12), Offset(-4.7, 16.9), Offset(-5.4, -2)];
const trees = [
  Offset(2.5, 1.05),
  Offset(-5.85, .55),
  Offset(-6.63, 3.06),
  Offset(6.1, 6),
  Offset(2.9, 8),
  Offset(2.9, 14.5),
  Offset(8.8, 18),
  Offset(6, 20),
  Offset(-3, 19),
  Offset(-6, 15.2),
  Offset(-6, -4),
  Offset(6, -3),
  Offset(9, -.7),
  Offset(-.25, -5),
  // The row of birches along the eastern houses.
  Offset(9.56, 8.2),
  Offset(9.56, 10.89),
  Offset(9.56, 13.58),
  Offset(9.56, 16.27),
];
const lamps = [Offset(-1.14, 3.5), Offset(3.14, 7), Offset(3.1, 16.7), Offset(-1.5, 13), Offset(-6.4, -1), Offset(5, -3), Offset(9, 11.3), Offset(-5.5, 20.5)];
const tables = [Offset(-3.7, 3.7), Offset(-5.8, 2.35)];
const planters = [Offset(-2.243, 5.313), Offset(-4.94, 5.23), Offset(-2.5, 2.63), Offset(-1.68, 8.61)];

double angleDelta(double target, double current) => (target - current + math.pi) % (2 * math.pi) - math.pi;

class Walker {
  Walker(this.pos, this.yaw, [this.path = const []]);
  Offset pos;
  double yaw, step = 0, stride = 0;
  final List<Offset> path;
  int next = 0;
  double pause = 0;

  /// A resident on a round stops for a player who comes close. They used to
  /// stop only at arm's length, so they walked off while still on offer to
  /// talk to, and the talk button changed name on the way to pressing it.
  static const halt = 2.6;

  void face(double dt, Offset player) {
    yaw += angleDelta(math.atan2(player.dx - pos.dx, player.dy - pos.dy), yaw) * math.min(1, dt * 7);
  }

  void patrol(double dt, Offset player) {
    if (path.isEmpty) return;
    final delta = path[next] - pos;
    if (delta.distance < .05) {
      next = (next + 1) % path.length;
      pause = 1.7;
      return;
    }
    final near = (player - pos).distance < halt;
    if (pause > 0 || near) {
      pause -= dt;
      stride = 0;
      if (near) face(dt, player);
      return;
    }
    yaw += angleDelta(math.atan2(delta.dx, delta.dy), yaw) * math.min(1, dt * 8);
    pos += delta * (math.min(dt * .8, delta.distance) / delta.distance);
    step += dt * 5.5;
    stride = math.sin(step) * .75;
  }
}

class Neighborhood extends ChangeNotifier {
  Neighborhood({MovementSettings? movement}) : movement = movement ?? MovementSettings();
  final MovementSettings movement;
  final player = Walker(Offset.zero, 0);
  final people = _pondCrew();
  int zone = 1;
  bool inside = false;
  HomeLayout? flat;
  Map<String, Object>? roomScene;
  Fixture? resting;
  void updateRoom(HomeLayout layout) {
    resting = null;
    flat = layout;
    roomScene = layout.scene;
    sceneRevision++;
    if (!layout.canStand(player.pos)) player.pos = HomeLayout.entry;
    notifyListeners();
  }

  void enterRoom(HomeLayout layout) {
    // Set the room before the first paint to avoid building a café and
    // its residents for a single frame on the way through the door.
    _visit(StreetShop.home.zone, interior: true, room: layout);
    notifyListeners();
  }

  void leaveRoom({Neighbor? visitor}) {
    _visit(StreetShop.home.zone, visitor: visitor);
    player.pos = StreetShop.home.pos - const Offset(1.45, 0);
    yaw = player.yaw = -math.pi / 2;
    notifyListeners();
  }

  Fixture? get furniture => resting ?? flat?.nearest(player.pos);
  bool get atWindow => flat != null && (player.pos - HomeLayout.window).distance < 1.4;

  int lighting = 0, weather = 0;
  String sky = '', poster = '';
  String? Function(int setting)? portrait;
  String patch = '', trick = '';
  double trickStart = 0;
  List<int> shops = const [0, 0, 0];
  List<String> signs = const ['', '', ''];

  /// Whether the learner reads Russian in Latin letters first (the app's
  /// choice for the course): shop signs and street names are then painted in
  /// those letters. A sign has room for one writing only.
  bool latin = false;
  String sign(String text) => latin ? romanize(text) : text;
  int festival = 0;
  int decoration = 0;
  Offset? treasure;
  String object = '';
  Neighbor? leader;
  Offset? destination;
  // The resident the running mission needs next. They stay where they are
  // until the player arrives: the arrow used to chase someone on a round.
  Neighbor? awaited;
  bool get guiding => leader != null && destination != null;
  double get north => zone == 1
      ? 21.6
      : zone == 8
      ? 5.15
      : zone == 2
      ? 10.5
      : 6.9;
  double get west => zone == 1 ? -7.5 : -6.32;
  double get east => zone == 1 ? 10 : 6.32;
  double get south => -5.5;
  int? get edge {
    if (inside) return null;
    final p = player.pos;
    if (p.dy > north - .94) return 0;
    if (p.dx > east - .94) return 1;
    if (p.dy < south + .94) return 2;
    if (p.dx < west + .94) return 3;
    return null;
  }

  Offset get door => zone == 1 ? const Offset(-2.38, 4.74) : Offset(0, north - 1.56);
  bool get entering => !inside && (player.pos - door).distance < 2.2;
  late final List<Rect> limits = [];
  final residentsHere = <Neighbor>[];
  // Layout/appearance changes are rare compared with walking frames.
  int sceneRevision = 0;
  void refreshSky() {
    sceneRevision++;
    notifyListeners();
  }

  List<StreetShop> shopsHere = [];
  StreetShop? get nearbyShop {
    for (final shop in shopsHere) {
      if ((shop.pos - player.pos).distance < 2.05) return shop;
    }
    return null;
  }

  void visit(int next, {bool interior = false, Neighbor? visitor, int? edgeFrom}) {
    _visit(next, interior: interior, visitor: visitor, edgeFrom: edgeFrom);
    notifyListeners();
  }

  void _visit(int next, {bool interior = false, Neighbor? visitor, int? edgeFrom, HomeLayout? room}) {
    final from = player.pos, view = yaw;
    final out = inside && flat == null && !interior && room == null && next == zone;
    // Going in by the door: remember the spot, to come back out on it.
    if (interior && room == null && !inside && next == zone && entering) {
      _doorstep = (from, view);
    } else if (!out && !(inside && interior)) {
      _doorstep = null;
    }
    _neutral();
    _reverseView = _blend = 0;
    framing.value = 0;
    engaged = talking = false;
    focus = leader = awaited = _chosen = null;
    destination = treasure = null;
    trick = '';
    zone = next;
    inside = interior;
    sceneRevision++;
    flat = room;
    roomScene = room?.scene;
    resting = null;
    people.clear();
    limits.clear();
    shopsHere = interior ? [] : StreetShop.values.where((s) => s.zone == next).toList();
    for (final shop in shopsHere) {
      // A doorway with its frame is longer than a booth.
      final doorway = shop == StreetShop.home || shop == StreetShop.furniture;
      if (shop.side) limits.add(Rect.fromCenter(center: shop.pos, width: 1.4, height: doorway ? 3.5 : 2.66));
    }
    yaw = player.yaw = 0;
    player.pos = Offset.zero;
    if (room != null) {
      player.pos = HomeLayout.entry;
    } else if (interior) {
      player.pos = const Offset(0, -3);
      people[hosts[zone]] = Walker(const Offset(-.31, .2), math.pi);
    } else if (zone == 1) {
      people.addAll(_pondCrew());
      people.remove(Neighbor.valentina);
      people.remove(Neighbor.dmitri);
      people[Neighbor.alina] = Walker(const Offset(2, 7.57), 3.42);
      people[Neighbor.boris] = Walker(const Offset(2, 14), 3.4);
      people[Neighbor.sonya] = Walker(const Offset(-3.8, -2), 1.84, const [Offset(.45, -3), Offset(1.13, 1.06), Offset(-3.8, -2)]);
      limits.addAll(obstacles);
    } else {
      final crew = Neighbor.values.where((n) => n.district == zone).toList()..sort((a, b) => a.slot - b.slot);
      const layout = [Offset(.85, 2.94), Offset(-1.45, 4.38), Offset(2.55, 4.34), Offset(-3.63, .84), Offset(3.98, -1.73)];
      for (final (j, n) in crew.indexed) {
        final home = layout[j];
        people[n] = Walker(
          home,
          [3.49, 2.74, 3.59, 2.0, -1.4][j],
          j == 3
              ? [const Offset(-2, -2.85), const Offset(1, -3), home]
              : j == 4
              ? [const Offset(3.6, 1), const Offset(2.35, -1), home]
              : const [],
        );
      }
      for (final d in [-1.0, 1.0]) {
        final old = zone == 0 || zone == 2;
        final orbit = zone == 4;
        limits.add(
          Rect.fromCircle(
            center: Offset(
              (old
                      ? (zone == 2 ? 4.95 : 1.95)
                      : orbit
                      ? 2.43
                      : zone == 8
                      ? 2.09
                      : 5.3) *
                  d,
              old
                  ? 3.85
                  : orbit
                  ? 3.32
                  : zone == 8
                  ? 3.47
                  : 3.55,
            ),
            radius: .38,
          ),
        );
        limits.add(
          Rect.fromCircle(
            center: Offset(
              (old
                      ? 3.86
                      : orbit
                      ? 4.72
                      : zone == 8
                      ? 4.08
                      : 5.5) *
                  d,
              old
                  ? 4.24
                  : orbit
                  ? 4.67
                  : zone == 8
                  ? 3.28
                  : 5.6,
            ),
            radius: .48,
          ),
        );
        // The slabs start at the front of the two booths, not behind it.
        if (zone == 2) limits.add(Rect.fromLTRB(d * 2.8 - 1.18, 4.5, d * 2.8 + 1.18, 12.075));
        // One stall is turned and its corner reaches into the aisle.
        if (zone == 2 && d > 0) limits.add(const Rect.fromLTRB(1.3, 6.5, 1.7, 8));
        if (zone == 8 || zone == 4) limits.add(Rect.fromCenter(center: Offset((orbit ? 2.89 : 3.09) * d, orbit ? 5.54 : 2.13), width: 1.12, height: 2.28));
      }
      if (zone == 4) limits.add(const Rect.fromLTRB(.85, 5.56, 3.45, 8));
    }
    if (!inside && visitor != null && !people.containsKey(visitor)) {
      people[visitor] = Walker(const Offset(-1.22, 1.73), 2.7);
    }
    residentsHere
      ..clear()
      ..addAll(people.keys);
    if (edgeFrom != null && !inside) {
      // Arrive on the side walked in from, as far along it as on leaving.
      final x = from.dx.clamp(west + 1.65, east - 1.65), y = from.dy.clamp(south + 1.56, north - 1.54);
      player.pos = _stand([Offset(x, south + 1.56), Offset(west + 1.65, y), Offset(x, north - 1.54), Offset(east - 1.65, y)][edgeFrom]);
      // The walker keeps going the same way and the view does not turn: it
      // used to swing round to follow, which put the camera inside the
      // venue for anyone walking down the street towards it.
      player.yaw = edgeFrom * math.pi / 2;
      yaw = view;
    } else if (out) {
      // Back on the street in front of the door, seen as on the way in, and
      // not in the middle of the district.
      final (spot, seen) = _doorstep ?? (door - const Offset(0, 1.3), 0.0);
      player.pos = _stand(spot);
      player.yaw = math.pi;
      yaw = seen;
      _doorstep = null;
    }
  }

  (Offset, double)? _doorstep;

  // What the scene draws only some of the time: the learner's own stall, the
  // premiere poster, and the ropes along the cinema's red carpet.
  List<Rect> get sometimes {
    if (inside || (zone != 0 && zone != 6)) return const [];
    if (zone == 6) return shops[1] > 0 ? const [Rect.fromLTRB(-6.4, 6.05, -2.85, 7.2)] : const [];
    return [
      if (shops[2] > 0) const Rect.fromLTRB(-6.4, 6.05, -3, 7.2),
      if (poster.isNotEmpty) const Rect.fromLTRB(1.9, 5.3, 4.45, 5.95),
      if (lighting == 2 || weather == 2) ...const [Rect.fromLTRB(-.88, 3.65, -.28, 7.2), Rect.fromLTRB(1.38, 3.65, 1.98, 7.2)],
    ];
  }

  /// The nearest place to stand around [p], away from the residents. Nobody
  /// arrives inside a wall, and a stall built where the player stands lets go.
  Offset _stand(Offset p) {
    bool free(Offset q) => _clear(q) && people.values.every((w) => (w.pos - q).distance > .75);
    if (free(p)) return p;
    for (double r = .2; r < 8; r += .2) {
      for (int i = 0; i < 16; i++) {
        final q = p + Offset.fromDirection(i * math.pi / 8, r);
        if (free(q)) return q;
      }
    }
    return p;
  }

  /// Whether a body may stand at [p]: inside the district and in nothing solid.
  bool canStand(Offset p) => _clear(p);

  bool _clear(Offset p) {
    if (flat case final home?) return home.canStand(p);
    // The counter's front is 1.2 m short of the back wall.
    if (inside) return p.dx.abs() < 2.95 && p.dy >= -4.9 && p.dy <= -1.45;
    if (zone == 1 && limits.isEmpty) return clear(p);
    return p.dx >= west && p.dx <= east && p.dy >= south && p.dy <= north && !limits.any((r) => r.contains(p)) && !sometimes.any((r) => r.contains(p));
  }

  // Leave a little space between the two actors when travelling via the map.
  void approach(Neighbor person) {
    final target = people[person]?.pos;
    if (target == null) return;
    for (int i = 0; i < 12; i++) {
      final angle = math.pi * i / 6;
      final p = target - Offset(math.sin(angle), math.cos(angle)) * 1.9;
      if (!_clear(p) || people.values.any((w) => (w.pos - p).distance < .75)) continue;
      player.pos = p;
      yaw = player.yaw = angle;
      if (reachable(person)) break;
    }
    notifyListeners();
  }

  void _follow(double dt) {
    final guide = people[leader];
    if (guide == null || destination == null || engaged) return;
    final v = destination! - guide.pos;
    guide.stride = 0;
    if (v.distance < .09 || (guide.pos - player.pos).distance > 4.8) return;
    guide.yaw = math.atan2(v.dx, v.dy);
    guide.pos += v * (math.min(dt * 1.44, v.distance) / v.distance);
    guide.step += dt * 7;
    if (!reduced) guide.stride = math.sin(guide.step) * .86;
  }

  static Map<Neighbor, Walker> _pondCrew() => {
    Neighbor.olga: Walker(const Offset(1.0, 3.3), math.pi, const [
      Offset(.66, -2.5),
      Offset(5, -2),
      Offset(7, 2.3),
      Offset(7, 7.2),
      Offset(.9, 7.2),
      Offset(1.0, 3.3),
    ])..pause = 4,
    Neighbor.dima: Walker(const Offset(-2.39, 4.45), 2.7),
    Neighbor.valentina: Walker(const Offset(3.27, 5.7), -2.8),
    Neighbor.dmitri: Walker(const Offset(.5, 14), math.pi, const [
      Offset(-.6, 8),
      Offset(-.55, 1.7),
      Offset(-1, -2.9),
      Offset(1.6, -3.2),
      Offset(1.95, 17.7),
      Offset(-3.2, 15.7),
      Offset(.5, 14),
    ]),
  };
  static final obstacles = <Rect>[
    cafeWalls,
    for (final r in [stall, pond, metro]) r.inflate(.3),
    for (final p in benches)
      if (p != benches[2]) Rect.fromCenter(center: p, width: 1.16, height: 2.36),
    // The third bench faces the path at an angle: two steps follow its seat.
    const Rect.fromLTRB(-5.9, 16.2, -4.6, 17.45),
    const Rect.fromLTRB(-4.6, 16.6, -3.5, 17.7),
    for (final p in trees) Rect.fromCircle(center: p, radius: .45),
    for (final p in lamps) Rect.fromCircle(center: p, radius: .41),
    // A table with its two chairs is wide and shallow.
    for (final p in tables) Rect.fromCenter(center: p, width: 2.1, height: 1.3),
    for (final p in planters) Rect.fromCircle(center: p, radius: .42),
  ];
  double time = 0, yaw = 0;
  bool reduced = false;

  // A contact has a fixed origin. Store the thumb direction in screen
  // coordinates so it stays valid even when no more pointer events arrive.
  // Radii are in logical pixels, measured from the original touch.
  static const deadZone = 6.0, _walkTravel = 44.0 / 1.6;
  static const _runStart = 90.0, _fullRun = 150.0;
  static const _turnSpeed = 1.92 * 1.10;
  /// A drag this long starts to run. The thumb ring shows the change.
  static const runFrom = _runStart;
  Offset? _origin;
  Offset? get origin => _origin;
  Offset _stick = Offset.zero;
  double _tilt = 0, _run = 0, _turnRate = 0, _reverseView = 0;
  bool get walking => _tilt > 0;
  bool get moving =>
      walking ||
      (guiding && (people[leader]!.pos - destination!).distance > .09 && (player.pos - people[leader]!.pos).distance <= 4.8) ||
      _reverseView > 0 ||
      transitioning;

  void _neutral() {
    _stick = Offset.zero;
    _tilt = _run = _turnRate = player.stride = 0;
  }

  void grab(Offset at) {
    _origin = at;
    _neutral();
  }

  void drag(Offset at, {bool digital = false, bool run = false}) {
    if (_origin == null || engaged) return;
    final v = at - _origin!;
    final radius = v.distance;
    if (radius <= deadZone) {
      _neutral();
      return;
    }
    _stick = v / radius;
    // Only the inner range responds to sensitivity. Keep a comfortable
    // walking zone at every setting, and ease into a run on longer drags.
    _tilt = digital ? 1 : ((radius - deadZone) / _walkTravel * (movement.sensitivity / 100)).clamp(0, 1);
    final t = digital ? (run ? 1.0 : 0.0) : ((radius - _runStart) / (_fullRun - _runStart)).clamp(0.0, 1.0);
    _run = t * t * (3 - 2 * t);
  }

  void stop() {
    _origin = null;
    _neutral();
    notifyListeners();
  }

  // Keep both actors at their real positions. A reversible interpolation
  // turns them towards each other and frames them from across the street.
  final framing = ValueNotifier<double>(0);
  @override
  void dispose() {
    framing.dispose();
    super.dispose();
  }

  Neighbor? focus;
  bool engaged = false, talking = false;
  double voiceEnergy = 0, _blend = 0;
  double get focusAmount => _blend * _blend * (3 - 2 * _blend);
  bool get transitioning => engaged ? _blend < 1 : _blend > 0;
  double get bearing {
    final v = people[focus]!.pos - player.pos;
    return math.atan2(v.dx, v.dy);
  }

  double poseYaw(Walker actor) {
    if (focus == null) return actor.yaw;
    if (actor != player && actor != people[focus]) return actor.yaw;
    final desired = bearing + (actor == player ? 0 : math.pi);
    final progress = math.min(1.0, focusAmount * 1.4);
    return actor.yaw + angleDelta(desired, actor.yaw) * progress;
  }

  void converse(Neighbor? who) {
    stop();
    engaged = who != null;
    talking = false;
    voiceEnergy = 0;
    if (who != null) {
      if (focus != who) _blend = 0;
      focus = who;
      people[who]!.stride = 0;
    }
    if (reduced) _blend = engaged ? 1 : 0;
    if (!engaged && _blend == 0) focus = null;
    framing.value = _blend;
    notifyListeners();
  }

  static bool clear(Offset point) => point.dx >= -7.5 && point.dx <= 10 && point.dy >= -5.5 && point.dy <= 21.6 && !obstacles.any((r) => r.contains(point));
  bool _free(Offset p) => _clear(p) && people.values.every((w) => (w.pos - p).distance > .62 || (w.pos - p).distance > (w.pos - player.pos).distance);

  void _moveAxis(Offset delta) {
    if (delta == Offset.zero) return;
    var end = player.pos + delta;
    if (_free(end)) {
      player.pos = end;
      return;
    }
    // Keep the clear part of a blocked step so the stopping distance does
    // not depend on speed or frame rate. Even the fastest step is < 123 mm.
    var safe = player.pos;
    for (int i = 0; i < 7; i++) {
      final middle = (safe + end) * .5;
      if (_free(middle)) {
        safe = middle;
      } else {
        end = middle;
      }
    }
    player.pos = safe;
  }

  void tick(double delta) {
    if (reduced && !moving) return;
    // Integrate missed frames in short steps to keep collisions solid.
    var remaining = delta.clamp(0.0, .15);
    if (moving && !_clear(player.pos)) player.pos = _stand(player.pos);
    while (remaining > 0) {
      final dt = math.min(remaining, 1 / 60);
      _advance(dt);
      remaining -= dt;
    }
    framing.value = _blend;
    notifyListeners();
  }

  void _advance(double dt) {
    time += dt;
    if (transitioning) {
      _blend = (_blend + dt * (engaged ? 1 / .64 : -1 / .46)).clamp(0, 1);
      if (_blend == 0) focus = null;
    }
    // Backing up reveals more pavement below the avatar. There is no
    // heading flip at the bottom of the stick, even across the +/-pi seam.
    final back = math.max(0.0, _stick.dy);
    final retreat = back * _tilt;
    _reverseView = reduced ? 0 : _reverseView + (retreat - _reverseView) * (1 - math.exp(-dt * 8));
    if (_reverseView < .001 && retreat == 0) _reverseView = 0;

    if (walking && !engaged) {
      resting = null;
      // Side input steers continuously. Soften small thumb errors near
      // vertical without changing the direction or speed of the walk.
      final side = _stick.dx;
      final steering = side * ((side.abs() - .06) / .94).clamp(0, 1);
      final targetRate = _turnSpeed * (movement.camera / 100) * _tilt * steering * (1 - .55 * back);
      final previousRate = _turnRate;
      _turnRate += (targetRate - _turnRate) * (1 - math.exp(-dt * 18));
      final turn = (previousRate + _turnRate) * .5 * dt;

      // Rotate the stick vector by the camera yaw halfway through this
      // step. A held side input traces the same arc at 30 and 60 fps.
      final heading = yaw + turn * .5 + math.atan2(side, -_stick.dy);
      yaw += turn;
      final start = player.pos;
      final ds = dt * (flat == null ? 3.05 : 2.32) * (movement.speed / 100) * _tilt * (1 + .6 * _run);
      _moveAxis(Offset(math.sin(heading) * ds, 0));
      _moveAxis(Offset(0, math.cos(heading) * ds));
      // Cover some of the extra distance with longer strides, so the
      // feet speed up naturally and stop swinging against an obstacle.
      final distance = (start - player.pos).distance;
      final strideLength = 1 + .3 * _run;
      player.step += distance * 4.8 / strideLength;
      player.stride = distance > .0001 && !reduced ? math.sin(player.step) * _tilt * strideLength : 0;
      final facing = angleDelta(heading, player.yaw) * (1 - math.exp(-dt * 20));
      player.yaw += facing.clamp(-16 * dt, 16 * dt);
    }
    _follow(dt);
    if (!reduced) {
      for (final e in people.entries) {
        if (e.key == focus || e.key == leader) continue;
        // Whoever the talk button names stays to be talked to, and so does
        // the person a mission is waiting on.
        if (e.key == awaited || e.key == _chosen) {
          final w = e.value..stride = 0;
          if ((player.pos - w.pos).distance < 7) w.face(dt, player.pos);
        } else {
          e.value.patrol(dt, player.pos);
        }
      }
    }
  }

  bool reachable(Neighbor person) {
    final target = people[person]?.pos;
    if (target == null) return false;
    final v = target - player.pos;
    if (v.distanceSquared > 5.12 * 5.12) return false;
    if (zone != 1 || inside) return true;
    // No reaching through the café or across the pond.
    for (int i = 1; i < 16; i++) {
      final x = player.pos.dx + v.dx * (i / 16);
      final y = player.pos.dy + v.dy * (i / 16);
      if (_inside(cafe, x, y) || _inside(metro, x, y) || _inside(pond, x, y) || (person != Neighbor.valentina && _inside(stall, x, y))) return false;
    }
    return true;
  }

  static bool _inside(Rect r, double x, double y) => x >= r.left && x < r.right && y >= r.top && y < r.bottom;

  // The resident last on offer. Two people at almost the same distance used
  // to swap places on the talk button with every step or turn of the head,
  // and the one it named kept walking until out of reach.
  Neighbor? _chosen;
  Neighbor? get nearest {
    Neighbor? result;
    double best = double.infinity, kept = double.infinity;
    for (final e in people.entries) {
      if (!reachable(e.key)) continue;
      final d = e.value.pos - player.pos;
      final a = angleDelta(math.atan2(d.dx, d.dy), yaw).abs();
      final score = d.distance + a * .75;
      if (e.key == _chosen) kept = score;
      if (score < best) {
        best = score;
        result = e.key;
      }
    }
    if (kept - best < .45) return _chosen;
    return _chosen = result;
  }
}

/// Pinhole camera with level verticals and an off-centre view frustum.
/// Objects in front of the player have increasing depth in camera space.
class StreetCamera {
  factory StreetCamera(Size size, Neighborhood world) {
    final w = size.width, h = size.height;
    final normalFocal = math.max(w * .46, h * .58);
    final reverse = world._reverseView;
    final normalDistance = math.max(4.9, w / h * 3.2) + .85 * reverse;
    final normalHorizon = h * (.419 - .04 * reverse);
    final normalEye = 2.94 + .2 * reverse;
    final player = world.player.pos;
    if (world.flat != null) {
      return StreetCamera._(size, world.yaw, player, math.max(w * .57, h * .525), h * (w < h ? .61 : .50), math.max(4.35, 3 * w / h), 4.08);
    }
    final npc = world.people[world.focus];
    if (npc == null || world.focusAmount == 0) {
      return StreetCamera._(size, world.yaw, player, normalFocal, normalHorizon, normalDistance, normalEye);
    }

    final t = world.focusAmount;
    final wide = w > h * 1.12;
    final apart = (npc.pos - player).distance;
    // Keep the dog in the space between Olga and the learner. Approach the
    // stall from the open side. The lens compensates for speaking distance.
    final side = wide || world.focus != Neighbor.olga ? 1.0 : -1.0;
    final depth = 3.55 + apart * 1.45;
    final scale = math.min(h * .224, w * .486);
    final offset = wide ? w * .19 : w * .149;
    // Frame the nearer shoulder at the edge, even several metres away.
    final span = offset + math.min(w * .34, h * .34) * (1 - apart / depth);
    final angle = math.asin((span / (apart * scale)).clamp(.12, .995));
    final desired = world.bearing - side * angle;
    final heading = world.yaw + angleDelta(desired, world.yaw) * t;
    final center = npc.pos - Offset(math.cos(desired), -math.sin(desired)) * (side * offset / scale);
    return StreetCamera._(
      size,
      heading,
      Offset.lerp(player, center, t)!,
      lerpDouble(normalFocal, scale * depth, t)!,
      lerpDouble(normalHorizon, h * (wide ? .365 : .46), t)!,
      lerpDouble(normalDistance, depth, t)!,
      lerpDouble(normalEye, 1.54, t)!,
    );
  }

  /// The software renderer uses a level projection, with a lower horizon
  /// than the tilted WebGL camera so the avatar stays in the same place.
  factory StreetCamera.roomView(Size size, Neighborhood world) {
    final seat = world.flat?.pieces[world.resting];
    final heading = seat == null ? world.yaw : -seat.turns * math.pi / 2;
    final focus = seat?.center ?? world.player.pos;
    final h = size.height;
    final k = math.max(size.width * .52, h * .62);
    final d = math.max(5.1, 4 * size.width / h);
    return StreetCamera._(size, heading, focus, k, h * .58 - 2.7 * k / d, d, 3.7);
  }

  StreetCamera._(this.size, this.heading, this.target, this.focal, this.horizon, this.distance, this.eye) : sin = math.sin(heading), cos = math.cos(heading);
  final Size size;
  final Offset target;
  final double heading, sin, cos, focal, horizon, distance, eye;
  double depth(Offset p) => distance + (p.dx - target.dx) * sin + (p.dy - target.dy) * cos;
  double side(Offset p) => (p.dx - target.dx) * cos - (p.dy - target.dy) * sin;
  Offset point(Offset p, double y) {
    final k = focal / math.max(.12, depth(p));
    return Offset(size.width * .5 + side(p) * k, horizon + (eye - y) * k);
  }

  bool visible(Offset p, double radius) => depth(p) + radius > .5 && side(p).abs() < depth(p) * size.width * .5 / focal + radius * 1.65;
  Neighbor? hit(Offset tap, Neighborhood world) {
    final visible = world.people.keys.where((n) => world.reachable(n)).toList()
      ..sort((a, b) => depth(world.people[a]!.pos).compareTo(depth(world.people[b]!.pos)));
    for (final n in visible) {
      final p = world.people[n]!.pos;
      if (depth(p) < 2) continue;
      final k = focal / depth(p);
      if (Rect.fromCenter(center: point(p, 1.05), width: math.max(54, k * 1.05), height: k * 2.5).contains(tap)) return n;
    }
    return null;
  }
}
