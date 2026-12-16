import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../core/content/content_bundle.dart';
import 'preferences.dart';

bool canVisitMoscow(Course? course) => course?.track.id == 'russian' && course?.source == 'fr';

enum Neighbor {
  olga('Olga', 'Au parc', 'greet_and_introduce'),
  dima('Dima', 'Au café', 'cafe_order_drink'),
  valentina('Valentina', 'Au marché', 'market_ask_price'),
  dmitri('Dmitri', 'Dans la rue', 'ask_directions');

  const Neighbor(this.label, this.place, this.lesson);
  final String label, place, lesson;
}

/// World positions use metres, with Offset.dy along the promenade (Z).
const cafe = Rect.fromLTRB(-8, 6, -2, 14);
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
  Offset(9, 1),
  Offset(-.25, -5),
];
const lamps = [Offset(-1.14, 3.5), Offset(3.14, 7), Offset(3.1, 16.7), Offset(-1.5, 13), Offset(-6.4, -1), Offset(5, -3), Offset(9, 11.3), Offset(-5.5, 20.5)];
const tables = [Offset(-3.7, 3.7), Offset(-5.8, 2.35)];

double angleDelta(double target, double current) => (target - current + math.pi) % (2 * math.pi) - math.pi;

class Walker {
  Walker(this.pos, this.yaw, [this.path = const []]);
  Offset pos;
  double yaw, step = 0, stride = 0;
  final List<Offset> path;
  int next = 0;
  double pause = 0;

  void patrol(double dt, Offset player) {
    if (path.isEmpty) return;
    final delta = path[next] - pos;
    if (delta.distance < .05) {
      next = (next + 1) % path.length;
      pause = 1.7;
      return;
    }
    if (pause > 0 || (player - pos).distance < 1.65) {
      pause -= dt;
      stride = 0;
      if ((player - pos).distance < 1.65) yaw += angleDelta(math.atan2(player.dx - pos.dx, player.dy - pos.dy), yaw) * math.min(1, dt * 7);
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
  final people = <Neighbor, Walker>{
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
    for (final r in [cafe, stall, pond, metro]) r.inflate(.3),
    for (final p in benches) Rect.fromCenter(center: p, width: 1.16, height: 2.36),
    for (final p in trees) Rect.fromCircle(center: p, radius: .45),
    for (final p in lamps) Rect.fromCircle(center: p, radius: .41),
    for (final p in tables) Rect.fromCircle(center: p, radius: .97),
  ];
  double time = 0, yaw = 0;
  bool reduced = false;

  // A contact has a fixed origin. Store the thumb direction in screen
  // coordinates so it stays valid even when no more pointer events arrive.
  // Radii are in logical pixels, measured from the original touch.
  static const deadZone = 6.0, _walkTravel = 44.0 / 1.6;
  static const _runStart = 90.0, _fullRun = 150.0;
  static const _turnSpeed = 1.92 * 1.10;
  Offset? _origin;
  Offset _stick = Offset.zero;
  double _tilt = 0, _run = 0, _turnRate = 0, _reverseView = 0;
  bool get walking => _tilt > 0;
  bool get moving => walking || _reverseView > 0 || transitioning;

  void _neutral() {
    _stick = Offset.zero;
    _tilt = _run = _turnRate = player.stride = 0;
  }

  void grab(Offset at) {
    _origin = at;
    _neutral();
  }

  void drag(Offset at, {bool digital = false}) {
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
    final t = digital ? 0.0 : ((radius - _runStart) / (_fullRun - _runStart)).clamp(0.0, 1.0);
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
  bool _free(Offset p) => clear(p) && people.values.every((w) => (w.pos - p).distance > .62 || (w.pos - p).distance > (w.pos - player.pos).distance);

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
      final ds = dt * 3.05 * (movement.speed / 100) * _tilt * (1 + .6 * _run);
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
    if (!reduced) {
      for (final e in people.entries) {
        if (e.key != focus) e.value.patrol(dt, player.pos);
      }
    }
  }

  bool reachable(Neighbor person) {
    final target = people[person]!.pos;
    final v = target - player.pos;
    if (v.distance > 5.12) return false;
    // No reaching through the café or across the pond.
    for (int i = 1; i < 16; i++) {
      final p = player.pos + v * (i / 16);
      if (cafe.contains(p) || metro.contains(p) || pond.contains(p) || (person != Neighbor.valentina && stall.contains(p))) return false;
    }
    return true;
  }

  Neighbor? get nearest {
    Neighbor? result;
    double best = double.infinity;
    for (final e in people.entries) {
      if (!reachable(e.key)) continue;
      final d = e.value.pos - player.pos;
      final a = angleDelta(math.atan2(d.dx, d.dy), yaw).abs();
      final score = d.distance + a * .75;
      if (score < best) {
        best = score;
        result = e.key;
      }
    }
    return result;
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
