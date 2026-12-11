import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'diorama_kit.dart';
import 'scene_models.dart';

/// The twelve places of the lessons, each a little diorama in soft 3D (see [Stage]): alive on its own, and
/// answering a touch.
///
/// A scene is laid out for any shape of picture, from a thumbnail to a wide banner: what hangs on the wall is
/// spread along it, one group of things stands at each end of the island, and the middle stays open for whoever is
/// speaking there.
class ScenePainter extends CustomPainter {
  ScenePainter({required this.sceneId, required this.variant, required this.animationProgress, this.parallaxOffset = Offset.zero, this.poke = 1, this.pokeAt});

  final SceneId sceneId;
  final SceneVariant variant;

  /// 0–1 through the scene's loop.
  final double animationProgress;
  final Offset parallaxOffset;

  /// 0–1 since the last touch (1: long ago) and where it landed, in the picture's own pixels.
  final double poke;
  final Offset? pokeAt;

  /// Pixels per stage unit: the stage is never smaller than [Stage.minWidth] by [Stage.minHeight] units, nor wider
  /// than [_maxWidth] (a sliver of a picture, as a layout squeezes it, shows the foot of its scene rather than a
  /// street a thousand houses long).
  static double unit(Size size) => math.max(math.min(size.height / Stage.minHeight, size.width / Stage.minWidth), size.width / _maxWidth);
  static const _maxWidth = 560.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || !size.isFinite) return;
    final u = unit(size);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(u);
    final touch = pokeAt;
    final stage = Stage(
      canvas,
      size.width / u,
      size.height / u,
      evening: variant == SceneVariant.evening,
      t: animationProgress,
      parallax: parallaxOffset,
      poke: poke,
      pokeAt: touch == null ? null : touch / u,
    );
    switch (sceneId) {
      case SceneId.cafe:
        _cafe(stage);
      case SceneId.street:
        _street(stage);
      case SceneId.airport:
        _airport(stage);
      case SceneId.market:
        _market(stage);
      case SceneId.home:
        _home(stage);
      case SceneId.office:
        _office(stage);
      case SceneId.transit:
        _transit(stage);
      case SceneId.restaurant:
        _restaurant(stage);
      case SceneId.gathering:
        _gathering(stage);
      case SceneId.station:
        _station(stage);
      case SceneId.park:
        _park(stage);
      case SceneId.clinic:
        _clinic(stage);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ScenePainter old) =>
      old.sceneId != sceneId ||
      old.variant != variant ||
      old.animationProgress != animationProgress ||
      old.parallaxOffset != parallaxOffset ||
      old.poke != poke ||
      old.pokeAt != pokeAt;
}

const _lavender = Color(0xFFEAE4FF);
const _warm = Color(0xFFFFF1DC);
const _white = Color(0xFFFFFDF7);
const _leaf = Color(0xFF58BD80);

/// The sun or moon and the clouds of an open sky: far away, so they slide the other way under a finger.
void _heavens(Stage s, Offset sun, {double r = 5.5, int clouds = 2, int seed = 0, double? cloudsAt}) {
  // In a low picture the sky is short: they stay in it.
  final at = Offset(sun.dx, math.max(sun.dy, r + 5));
  s.hang(at, depth: -1.2, reach: 0, () {
    s.sunMoon(at, r);
    s.clouds(math.max(cloudsAt ?? at.dy + 6, 10), n: clouds, seed: seed);
  });
}

void _cafe(Stage s) {
  final g = s.g;
  s.backdrop(_lavender, _warm);
  s.island(const Color(0xFFEBC79A), const Color(0xFFC0915F));
  s.wall(const Color(0xFFFFE6CF), skirting: const Color(0xFFF2C29A));

  // On the wall: the menu, a shelf of cups, the windows.
  s.hang(Offset(s.left + 26, g), depth: 0.2, () {
    s.board(Rect.fromLTWH(s.left + 13, g - 48, 25, 16));
    s.shelf(Offset(s.left + 12, g - 25), 28, const [Colors.white, Stage.coral, Colors.white, Stage.teal]);
  });
  for (final (i, x) in s.spread(110, inset: 62).indexed) {
    s.hang(Offset(x + 9, g), depth: 0.2, () => s.window(Rect.fromLTWH(x - 6, g - 47, 30, 25), seed: i));
  }
  for (final x in s.spread(64, inset: 36)) {
    s.hang(Offset(x, g - 40), depth: 0.5, () => s.pendant(x, g - 44, Stage.purple));
  }

  // The counter, with the machine and the pastries.
  final counter = s.left + 7;
  s.prop(Offset(counter + 20, s.mid), () {
    s.shadow(Offset(counter + 22, s.mid + 0.6), 25);
    s.box(Rect.fromLTRB(counter, s.mid - 13, counter + 40, s.mid), Stage.purple, top: 4, side: 3, topColor: Stage.cream);
    s.rect(Rect.fromLTRB(counter + 3, s.mid - 9.5, counter + 37, s.mid - 3), Stage.lighter(Stage.purple, 0.16), r: 1.2);
    s.espresso(Offset(counter + 11, s.mid - 15));
    s.pastries(Offset(counter + 29, s.mid - 15.2));
  });

  // A table by the window.
  void tableAt(double x) {
    s.prop(Offset(x - 19, s.front), () => s.stool(Offset(x - 19, s.front - 0.5), Stage.teal));
    s.prop(Offset(x, s.front), () {
      s.table(Offset(x, s.front), r: 10, height: 12);
      s.cup(Offset(x - 2.6, s.front - 12.6));
      s.ball(Offset(x + 4.2, s.front - 13.3), 1.5, const Color(0xFFE8B25A));
    });
  }

  s.prop(Offset(s.right - 10, s.back), depth: 0.6, () => s.plant(Offset(s.right - 10, s.back + 1), s: 1.15));
  if (s.w > 300) tableAt(s.w * 0.62);
  tableAt(s.right - 26);
}

void _street(Stage s) {
  final g = s.g;
  s.backdrop(const Color(0xFFB9E0FF), const Color(0xFFFFE9CF), outdoors: true);
  _heavens(s, Offset(s.w * 0.8, g - 66), clouds: s.w > 250 ? 3 : 2, seed: 3, cloudsAt: g - 60);
  s.island(const Color(0xFFDAD5EC), const Color(0xFFA9A1C8));

  // The fronts of the street.
  const fronts = [Color(0xFFFFC9B0), Color(0xFFCFC6FF), Color(0xFFBDEBD9), Color(0xFFFFE3A3), Color(0xFFFFC2D1)];
  for (final (i, x) in s.spread(31, inset: 12).indexed) {
    final height = 31 + Stage.rnd(i * 3 + 1) * 17;
    s.hang(Offset(x, g + 1), depth: 0.2, () {
      s.building(
        Rect.fromLTRB(x - 13, g + 1.5 - height, x + 13, g + 1.5),
        fronts[i % fronts.length],
        seed: i * 11,
        door: i.isEven ? Stage.coral : Stage.teal,
        awning: i % 3 == 0,
      );
    });
  }

  // Lanterns strung across, swaying.
  s.garland(g - 47, 6, 15, (at, i) {
    final sway = s.wave(4, i * 0.21) * 0.9;
    s.hang(at, depth: 0.6, reach: 30, () => s.lantern(at + Offset(sway, 5.2), const [Stage.coral, Stage.mustard, Stage.pink, Stage.teal][i % 4]));
  });

  // A food stall: something simmers.
  void stallAt(double x, Color awning, List<Color> goods) {
    s.prop(Offset(x, s.mid + 1), () {
      s.stall(Offset(x, s.mid + 1), width: 36, height: 29, a: awning);
      s.cyl(Rect.fromLTRB(x - 12, s.mid - 15, x - 4, s.mid - 10.6), Stage.slate, cap: 1.2, capColor: const Color(0xFFE8B25A));
      s.steam(Offset(x - 8, s.mid - 17), s: 1.3);
      for (final (i, color) in goods.indexed) {
        s.ball(Offset(x + 2 + i * 4.6, s.mid - 12.8), 2, color);
      }
    });
  }

  stallAt(s.left + 29, Stage.coral, const [Stage.coral, Stage.mustard, Color(0xFF8DB255)]);
  s.prop(Offset(s.left + 60, s.front), () => s.crate(Offset(s.left + 60, s.front + 0.5), const [Color(0xFFFF9F45), Color(0xFFFF9F45), Color(0xFF8DB255)]));
  if (s.w > 250) stallAt(s.w * 0.66, Stage.teal, const [Color(0xFFFF9F45), Stage.pink, Stage.mustard]);
  s.prop(Offset(s.right - 11, s.mid), () => s.streetLamp(Offset(s.right - 11, s.mid), height: 36));
  s.prop(Offset(s.right - 28, s.front), () {
    s.shadow(Offset(s.right - 27, s.front + 0.5), 10);
    s.box(Rect.fromLTRB(s.right - 36, s.front - 5, s.right - 21, s.front), Stage.cream, top: 2, side: 2);
    s.bush(Offset(s.right - 28, s.front - 5.6), s: 0.9);
  });
}

void _airport(Stage s) {
  final g = s.g;
  s.backdrop(_lavender, _warm);
  s.island(const Color(0xFFE6E9F5), const Color(0xFFAEB5D0));
  s.wall(const Color(0xFFE9EEF8));

  // The glass wall: the sky, the tower, a plane climbing away.
  final glass = Rect.fromLTRB(s.wallLeft + 5, g - 47, s.wallRight - 5, g - 7);
  s.hang(Offset(s.cx, g), depth: 0.2, reach: 0, () {
    s.rect(glass.inflate(1.4), _white, r: 4);
    s.canvas.save();
    s.canvas.clipRRect(RRect.fromRectAndRadius(glass, const Radius.circular(3)));
    s.sky(glass, seed: 2);
    s.clouds(g - 40, n: 2, s: 0.8, seed: 7, from: glass.left, to: glass.right);
    s.rect(Rect.fromLTRB(glass.left, g - 13, glass.right, glass.bottom), const Color(0xFFBFD3C2));
    final tower = glass.left + glass.width * 0.2;
    s.rect(Rect.fromLTRB(tower - 1.5, g - 31, tower + 1.5, g - 12), const Color(0xFFD5D9E8));
    s.soft(Rect.fromLTRB(tower - 4.4, g - 36, tower + 4.4, g - 30), const Color(0xFF9FD4FF), r: 1.6);
    s.rect(Rect.fromLTRB(tower - 5, g - 37.4, tower + 5, g - 35.8), Stage.slate, r: 0.6);
    final p = s.run(1, 0.15);
    s.plane(Offset(glass.left - 18 + p * (glass.width + 36), g - 15 - p * 30), 0.95, tilt: -0.24);
    s.canvas.restore();
    for (var x = glass.left + 26; x < glass.right - 10; x += 26) {
      s.line(Offset(x, glass.top), Offset(x, glass.bottom), _white, 1.1);
    }
  });

  // Departures, changing now and then.
  s.hang(Offset(s.left + 28, g - 46), depth: 0.4, () {
    for (final x in [s.left + 19.0, s.left + 37.0]) {
      s.line(Offset(x, -300), Offset(x, g - 56), Stage.slate, 0.6);
    }
    s.board(Rect.fromLTWH(s.left + 13, g - 56, 30, 15), live: true, frame: Stage.slate);
  });

  // The check-in desk.
  final desk = s.left + 8;
  s.prop(Offset(desk + 17, s.mid), () {
    s.shadow(Offset(desk + 19, s.mid + 0.6), 22);
    s.box(Rect.fromLTRB(desk, s.mid - 12, desk + 34, s.mid), Colors.white, top: 3.6, side: 3, topColor: const Color(0xFFDDE3F3));
    s.rect(Rect.fromLTRB(desk, s.mid - 5.4, desk + 34, s.mid - 2.8), Stage.purple);
    s.monitor(Offset(desk + 11, s.mid - 13.8), s: 0.7);
  });

  // Seats and luggage.
  if (s.w > 230) s.prop(Offset(s.w * 0.36, s.back + 1), depth: 0.6, () => s.plant(Offset(s.w * 0.36, s.back + 1.5), kind: 2, s: 1.1, pot: Colors.white));
  if (s.w > 320) s.prop(Offset(s.w * 0.62, s.mid + 1), () => s.seats(Offset(s.w * 0.62, s.mid + 1), 3, Stage.purple));
  s.prop(Offset(s.right - 20, s.mid + 1), () => s.seats(Offset(s.right - 20, s.mid + 1), 3, Stage.teal));
  s.prop(Offset(s.right - 49, s.front), () => s.suitcase(Offset(s.right - 49, s.front), Stage.coral));
  s.prop(Offset(s.right - 40, s.front + 1), () => s.suitcase(Offset(s.right - 40, s.front + 1), Stage.mustard, s: 0.75));
}

void _market(Stage s) {
  final g = s.g;
  s.backdrop(const Color(0xFFFFE3CC), const Color(0xFFFFF3DD));
  s.island(const Color(0xFFF0D2A4), const Color(0xFFC49A62));
  s.wall(const Color(0xFFF7DBB2), skirting: const Color(0xFFE0B581));

  // Arches along the wall: a weaving hangs in one, jars stand in the next. Copper lamps sway on their cords.
  const weavings = [Stage.coral, Stage.purple, Stage.teal];
  for (final (i, x) in s.spread(40, inset: 26).indexed) {
    final f = Rect.fromLTRB(x - 14, g - 46, x + 14, g + 1.5);
    s.hang(Offset(x, g), depth: 0.2, () {
      s.fill(Stage.arch(f), f, const Color(0xFFC98A55), const Color(0xFFE9BB85));
      if (i.isEven) {
        s.tapestry(Rect.fromLTRB(x - 8, g - 37, x + 8, g - 8), weavings[(i ~/ 2) % 3], Stage.cream, Stage.mustard);
      } else {
        s.shadow(Offset(x, g + 0.6), 11);
        s.cyl(Rect.fromLTRB(x - 7.4, g - 18, x - 3.4, g - 10), const Color(0xFFD9824E), cap: 0.8);
        s.ball(Offset(x - 5.4, g - 6.4), 6.6, const Color(0xFFD9824E));
        s.ball(Offset(x + 6, g - 4.2), 4.6, const Color(0xFF4F7FD9));
      }
    });
  }
  for (final x in s.spread(70, inset: 46)) {
    s.hang(Offset(x, g - 40), depth: 0.5, () => s.pendant(x, g - 44, const Color(0xFFD98A4E), s: 0.9, swing: s.wave(3, x * 0.011) * 1.1));
  }

  // Sacks of spice.
  final sacks = s.left + 11;
  for (final (dx, row, spice, size) in const [
    (0.0, 0, Color(0xFFE0563B), 1.0),
    (14.0, 0, Color(0xFFF2B33D), 1.0),
    (28.0, 0, Color(0xFF8DB255), 1.0),
    (7.0, 1, Color(0xFFB5651D), 0.9),
    (21.0, 1, Color(0xFFF4D58A), 0.9),
  ]) {
    final at = Offset(sacks + dx, row == 0 ? s.mid : s.front + 1.4);
    s.prop(at, reach: 30, () => s.sack(at, spice, s: size));
  }

  // A stall of pots and fruit, rolled carpets leaning by it.
  final stall = s.right - 30;
  s.prop(Offset(stall - 30, s.front), () {
    for (final (i, color) in const [Stage.coral, Stage.purple, Stage.mustard].indexed) {
      s.canvas.save();
      s.canvas.translate(stall - 33.0 + i * 4.4, s.front);
      s.canvas.rotate(-0.16 + i * 0.1);
      s.cyl(Rect.fromLTRB(-2.2, -19.0 + i * 2, 2.2, 0), color, cap: 0.8);
      s.canvas.restore();
    }
  });
  s.prop(Offset(stall, s.mid + 1), () {
    s.stall(Offset(stall, s.mid + 1), width: 36, height: 29, a: Stage.teal);
    s.cyl(Rect.fromLTRB(stall - 14, s.mid - 16.4, stall - 9, s.mid - 10.6), const Color(0xFF4F7FD9));
    s.cup(Offset(stall - 5, s.mid - 10.8), s: 0.85);
    s.ball(Offset(stall + 3, s.mid - 12.9), 2.3, const Color(0xFFFF9F45));
    s.ball(Offset(stall + 8, s.mid - 12.7), 2.2, const Color(0xFFE0563B));
  });
}

void _home(Stage s) {
  final g = s.g;
  s.backdrop(_lavender, _warm);
  s.island(const Color(0xFFE6C39A), const Color(0xFFBB8E5E));
  s.wall(const Color(0xFFE3ECF8), skirting: Colors.white);

  final window = (s.w < 200 ? s.cx : s.w * 0.42) - 15;
  s.hang(Offset(window + 15, g), depth: 0.2, () => s.window(Rect.fromLTWH(window, g - 47, 30, 26), curtains: Stage.coral, seed: 4));
  s.hang(Offset(s.right - 30, g - 40), depth: 0.2, () {
    if (s.w >= 150) s.picture(Rect.fromLTWH(s.right - 43, g - 48, 14, 11), Stage.wood, const Color(0xFFCFEAFF));
    s.picture(Rect.fromLTWH(s.right - 25, g - 46, 10, 13), Colors.white, const Color(0xFFFFE9CF), kind: 1);
  });

  // Books and a lamp.
  s.prop(Offset(s.left + 20, s.back), depth: 0.5, () => s.bookshelf(Rect.fromLTRB(s.left + 9, s.back - 37, s.left + 31, s.back), shelves: 4, seed: 3));
  s.prop(Offset(s.left + 43, s.back + 2), depth: 0.7, () => s.floorLamp(Offset(s.left + 43, s.back + 2.5), height: 34));

  // A rug, the cat on it.
  s.rug(Offset(s.cx, s.mid + 3), math.min(42, s.w * 0.22), 5, const Color(0xFFFFD9C9), Stage.coral);
  s.prop(Offset(s.w * 0.36, s.mid + 3), reach: 26, () => s.cat(Offset(s.w * 0.36, s.mid + 3.8)));

  // The sofa, tea beside it.
  final sofa = s.right - 27;
  s.prop(Offset(s.right - 7, s.back), depth: 0.5, () => s.plant(Offset(s.right - 7, s.back + 0.5), kind: 2, s: 1.2));
  s.prop(Offset(sofa, s.mid + 2), () => s.sofa(Offset(sofa, s.mid + 2), const Color(0xFF8C7BEF), width: 38));
  s.prop(Offset(sofa - 32, s.front), () {
    s.table(Offset(sofa - 32, s.front), r: 5.5, height: 8, top: Stage.wood);
    s.cup(Offset(sofa - 32, s.front - 8.6), color: Stage.cream);
  });
}

/// The city through an office window.
void _cityWindow(Stage s, Rect f, int seed) {
  s.window(f, seed: seed, cross: false);
  s.canvas.save();
  s.canvas.clipRRect(RRect.fromRectAndRadius(f, const Radius.circular(1.8)));
  const towers = [Color(0xFFB9B0EC), Color(0xFFA79CE4), Color(0xFFCBC4F4)];
  const n = 6;
  final each = f.width / n;
  for (var i = 0; i < n; i++) {
    final height = f.height * (0.28 + Stage.rnd(seed * 9 + i) * 0.46);
    final tower = Rect.fromLTRB(f.left + i * each + 0.3, f.bottom - height, f.left + (i + 1) * each - 0.3, f.bottom);
    s.rect(tower, towers[i % 3]);
    for (var y = tower.top + 1.6; y < tower.bottom - 1; y += 2.6) {
      for (var x = tower.left + 1.2; x < tower.right - 1; x += 2.2) {
        final lit = s.evening && Stage.rnd((x * 7 + y * 13).round() + seed) > 0.45;
        s.canvas.drawRect(
          Rect.fromLTWH(x, y, 1.1, 1.3),
          Paint()..color = lit ? const Color(0xFFFFDE96) : Colors.white.withValues(alpha: s.evening ? 0.08 : 0.4),
        );
      }
    }
  }
  s.canvas.restore();
  s.line(f.topCenter, f.bottomCenter, const Color(0xFFFFFBF2), 1);
}

void _office(Stage s) {
  final g = s.g;
  s.backdrop(_lavender, _warm);
  s.island(const Color(0xFFDDD9F0), const Color(0xFFA9A2CC));
  s.wall(const Color(0xFFF3F0FF), skirting: const Color(0xFFD9D3F5));

  for (final (i, x) in s.spread(120, inset: 64).indexed) {
    s.hang(Offset(x, g), depth: 0.2, () => _cityWindow(s, Rect.fromLTRB(x - 22, g - 48, x + 22, g - 20), i));
  }
  s.hang(Offset(s.left + 19, g - 44), depth: 0.2, () => s.clock(Offset(s.left + 19, g - 45), 4.6));
  if (s.w >= 160) {
    // Notes pinned to a board.
    final board = Rect.fromLTWH(s.right - 42, g - 48, 18, 13);
    s.hang(board.center, depth: 0.2, () {
      s.rect(board.inflate(0.9), Stage.wood, r: 1.4);
      s.rect(board, const Color(0xFFEBCB9C), r: 0.8);
      for (final (i, color) in const [Stage.mustard, Stage.pink, Color(0xFF9FD8FF), Stage.teal, Stage.coral, Colors.white].indexed) {
        s.rect(Rect.fromLTWH(board.left + 1.6 + (i % 3) * 5.4, board.top + 1.6 + (i ~/ 3) * 5.4, 3.8, 3.8), color, r: 0.4);
      }
    });
  }

  // A desk at work.
  void deskAt(double x, Color mug) {
    s.prop(Offset(x, s.mid + 1), () {
      s.desk(Offset(x, s.mid + 1), width: 38);
      final top = s.mid + 1 - 12 - 3.4;
      s.monitor(Offset(x - 6, top), s: 0.85);
      s.cup(Offset(x + 9, top + 0.8), color: mug, s: 0.8);
      // A desk lamp bent over the work.
      s.glow(Offset(x + 12.5, top - 2), 9, Stage.lampLight, o: 0.5 * s.lamp);
      s.stroke(
        Path()
          ..moveTo(x + 16, top + 0.4)
          ..lineTo(x + 17.4, top - 7)
          ..lineTo(x + 13.4, top - 9.4),
        Stage.slate,
        0.8,
      );
      s.soft(Rect.fromLTWH(x + 10.4, top - 10.6, 4.6, 2.6), Stage.mustard, r: 1.2);
    });
    if (s.w >= 140) s.prop(Offset(x + 31, s.front), () => s.chair(Offset(x + 31, s.front + 0.5), Stage.purple, facingLeft: true));
  }

  // A cabinet, a plant on it; a tall plant beside.
  s.prop(Offset(s.right - 21, s.back), depth: 0.5, () {
    s.shadow(Offset(s.right - 20, s.back + 0.5), 16);
    s.box(Rect.fromLTRB(s.right - 34, s.back - 17, s.right - 9, s.back), Colors.white, top: 3, side: 2.6);
    for (final y in [s.back - 11.5, s.back - 5.8]) {
      s.line(Offset(s.right - 32, y), Offset(s.right - 11, y), const Color(0xFFD9D3F5), 0.5);
      s.rect(Rect.fromCenter(center: Offset(s.right - 21.5, y + 2.6), width: 4, height: 0.9), Stage.steel, r: 0.4);
    }
    s.plant(Offset(s.right - 15, s.back - 18.6), s: 0.8);
    s.box(Rect.fromLTRB(s.right - 31, s.back - 21.4, s.right - 23, s.back - 19.4), Stage.coral, top: 1.2, side: 1, r: 0.3);
    s.box(Rect.fromLTRB(s.right - 30.4, s.back - 24.4, s.right - 23.6, s.back - 22.6), Stage.teal, top: 1.2, side: 1, r: 0.3);
  });
  deskAt(s.left + 27, Stage.coral);
  if (s.w > 300) deskAt(s.w * 0.6, Stage.teal);
  s.prop(Offset(s.right - 47, s.mid + 2), () => s.plant(Offset(s.right - 47, s.mid + 2), kind: 2, s: 1.1, pot: Colors.white));
}

/// Hills rolling past a train window, [speed] times through the loop.
void _hills(Stage s, Rect band, {required double period, required double height, required int speed, required double base, required Color color}) {
  var x = band.left - s.run(speed) * period;
  final path = Path()
    ..moveTo(x, band.bottom)
    ..lineTo(x, base);
  while (x < band.right + period) {
    path.quadraticBezierTo(x + period / 2, base - height * 2, x + period, base);
    x += period;
  }
  path
    ..lineTo(x, band.bottom)
    ..close();
  s.canvas.drawPath(path, Paint()..color = s.c(color));
}

void _trainSeat(Stage s, Offset at, {required bool facingLeft, required Color color}) {
  final d = facingLeft ? -1.0 : 1.0;
  s.shadow(at, 6.6);
  s.box(Rect.fromLTRB(at.dx - 5, at.dy - 5, at.dx + 5, at.dy), Stage.slate, top: 1, side: 1.4);
  s.soft(Rect.fromLTWH(at.dx - d * 5 - 2.6, at.dy - 25, 5.2, 19), color, r: 2.6);
  s.soft(Rect.fromLTWH(at.dx - d * 5 - 2.2, at.dy - 26.6, 4.4, 5.6), Stage.lighter(color, 0.3), r: 2);
  s.soft(Rect.fromLTWH(at.dx - 6, at.dy - 9, 12, 4.4), Stage.lighter(color, 0.08), r: 2);
}

void _transit(Stage s) {
  final g = s.g;
  s.backdrop(_lavender, _warm);
  s.island(const Color(0xFFD3D8EA), const Color(0xFF9AA2C2));
  s.wall(const Color(0xFFF6F3EC), skirting: const Color(0xFFD8D3C6));

  // One landscape runs past every window.
  final windows = [for (final x in s.spread(44, inset: 26)) Rect.fromLTRB(x - 16, g - 42, x + 16, g - 19)];
  final glass = Path();
  for (final f in windows) {
    s.rect(f.inflate(1.5), Stage.steel, r: 6.4);
    glass.addRRect(RRect.fromRectAndRadius(f, const Radius.circular(5)));
  }
  final band = Rect.fromLTRB(s.wallLeft, g - 42, s.wallRight, g - 19);
  s.canvas.save();
  s.canvas.clipPath(glass);
  s.sky(band, seed: 6);
  _hills(s, band, period: 66, height: 7, speed: 2, base: g - 26, color: const Color(0xFFBFE3C0));
  _hills(s, band, period: 42, height: 4.4, speed: 5, base: g - 22.5, color: const Color(0xFF8DCF9A));
  for (var k = 0; k < (band.width / 60).ceil() + 1; k++) {
    final x = band.left + (k * 60 - s.run(9) * 60);
    s.line(Offset(x, band.top), Offset(x, band.bottom), Stage.slate, 0.8);
  }
  s.canvas.restore();

  // The rack above, bags on it.
  s.hang(Offset(s.cx, g - 50), depth: 0.3, reach: 0, () {
    for (final (i, x) in s.spread(58, inset: 22).indexed) {
      s.soft(Rect.fromCenter(center: Offset(x, g - 50.6), width: 12, height: 5.6), const [Stage.coral, Stage.teal, Stage.mustard][i % 3], r: 1.8);
    }
    s.box(Rect.fromLTRB(s.wallLeft + 6, g - 47.8, s.wallRight - 6, g - 46.4), Stage.steel, top: 1.6, side: 1.2, r: 0.4);
  });

  // Seats facing each other across a little table.
  void bay(double x, Color color) {
    s.prop(Offset(x - 16, s.mid + 2), () => _trainSeat(s, Offset(x - 16, s.mid + 2), facingLeft: false, color: color));
    s.prop(Offset(x + 16, s.mid + 2), () => _trainSeat(s, Offset(x + 16, s.mid + 2), facingLeft: true, color: color));
    s.prop(Offset(x, s.mid + 2), reach: 24, () {
      s.rect(Rect.fromLTRB(x - 0.8, s.mid - 8, x + 0.8, s.mid + 2), Stage.slate);
      s.box(Rect.fromLTRB(x - 5.4, s.mid - 9.6, x + 5.4, s.mid - 8.2), _white, top: 2, side: 1.4, r: 0.5);
      s.cup(Offset(x - 1, s.mid - 10.4), s: 0.7, color: Stage.cream);
    });
  }

  for (final x in [if (s.w > 170) s.w * 0.31, if (s.w > 170) s.w * 0.69]) {
    s.hang(Offset(x, s.back + 2), depth: 0.6, reach: 0, () => s.soft(Rect.fromLTRB(x - 0.8, g - 50, x + 0.8, s.back + 2), Stage.mustard, r: 0.8));
  }
  bay(s.left + 27, Stage.purple);
  if (s.w > 300) bay(s.cx, Stage.teal);
  bay(s.right - 29, Stage.purple);
}

void _restaurant(Stage s) {
  final g = s.g;
  s.backdrop(_lavender, _warm);
  s.island(const Color(0xFFD9AE80), const Color(0xFFA6734A));
  s.wall(const Color(0xFFF9D5C4), dado: const Color(0xFFB8696E), dadoHeight: 17, skirting: const Color(0xFF8E4A55));

  // Arched windows onto the courtyard, a lamp on the wall at each side.
  for (final (i, x) in s.spread(120, inset: 64).indexed) {
    final f = Rect.fromLTRB(x - 12, g - 48, x + 12, g - 20);
    s.hang(Offset(x, g), depth: 0.2, () {
      s.fill(Stage.arch(f.inflate(1.5)), f, _white, Stage.cream);
      s.canvas.save();
      s.canvas.clipPath(Stage.arch(f));
      s.sky(f, seed: i + 3);
      s.ball(Offset(x - 5, f.bottom - 2), 7, _leaf);
      s.ball(Offset(x + 7, f.bottom), 5.4, const Color(0xFF3F9E69));
      s.canvas.restore();
      s.line(Offset(x, f.top), Offset(x, f.bottom), _white, 1);
      s.box(Rect.fromLTRB(f.left - 2.6, f.bottom + 1.3, f.right + 2.6, f.bottom + 2.9), _white, top: 1, side: 1, r: 0.4);
    });
    for (final dx in const [-24.0, 24.0]) {
      s.hang(Offset(x + dx, g - 34), depth: 0.3, reach: 20, () {
        s.glow(Offset(x + dx, g - 36), 13, Stage.lampLight, o: 0.55 * s.lamp);
        s.rect(Rect.fromLTRB(x + dx - 0.5, g - 33, x + dx + 0.5, g - 29), Stage.darkWood);
        s.soft(Rect.fromLTRB(x + dx - 2.6, g - 38.6, x + dx + 2.6, g - 33), Stage.mustard, r: 1.4);
      });
    }
  }
  if (s.w > 200) {
    s.hang(
      Offset(s.left + 16, g - 40),
      depth: 0.2,
      () => s.picture(Rect.fromLTWH(s.left + 10, g - 47, 13, 16), Stage.darkWood, const Color(0xFFFFE9CF), kind: 1),
    );
    s.hang(Offset(s.right - 20, g - 40), depth: 0.2, () => s.picture(Rect.fromLTWH(s.right - 28, g - 46, 15, 12), Stage.darkWood, const Color(0xFFCFEAFF)));
  }

  // Tables laid for two, a candle on each.
  void tableAt(double x) {
    s.prop(Offset(x - 17, s.front - 1), reach: 26, () => s.chair(Offset(x - 17, s.front - 1.5), const Color(0xFF8A5A45)));
    s.prop(Offset(x + 17, s.front - 1), reach: 26, () => s.chair(Offset(x + 17, s.front - 1.5), const Color(0xFF8A5A45), facingLeft: true));
    s.prop(Offset(x, s.front - 1), () {
      s.clothTable(Offset(x, s.front - 1), r: 10, height: 12);
      final top = s.front - 13.3;
      for (final dx in const [-5.6, 5.6]) {
        s.oval(Rect.fromCenter(center: Offset(x + dx, top + 0.5), width: 5.4, height: 1.7), const Color(0xFFE9E4F5));
      }
      s.candle(Offset(x, top));
    });
  }

  s.prop(Offset(s.right - 7, s.back), depth: 0.5, () => s.plant(Offset(s.right - 7, s.back + 0.5), kind: 2, s: 1.2, pot: _white));
  tableAt(s.left + 31);
  if (s.w > 330) tableAt(s.w * 0.36);
  if (s.w > 330) tableAt(s.w * 0.64);
  tableAt(s.right - 33);
}

void _gathering(Stage s) {
  final g = s.g;
  s.backdrop(const Color(0xFFB5DCFF), const Color(0xFFFFD9B8), outdoors: true);
  _heavens(s, Offset(s.w * 0.2, g - 36), r: 6.5, seed: 5, cloudsAt: g - 60);

  // The city beyond the roof.
  s.hang(Offset(s.cx, g), depth: -0.5, reach: 0, () {
    const far = [Color(0xFFC9C0F2), Color(0xFFB8AEEB), Color(0xFFD6CEF7)];
    var x = -6.0;
    for (var i = 0; x < s.w + 6; i++) {
      final width = 11 + Stage.rnd(i * 5) * 9, height = 14 + Stage.rnd(i * 5 + 1) * 26;
      final tower = Rect.fromLTRB(x, g + 4 - height, x + width, g + 8);
      s.rect(tower, far[i % 3], r: 1);
      for (var y = tower.top + 2.4; y < g - 9; y += 3.4) {
        for (var wx = tower.left + 1.6; wx < tower.right - 1.6; wx += 2.8) {
          final lit = s.evening && Stage.rnd((wx * 5 + y * 11).round()) > 0.5;
          s.canvas.drawRect(
            Rect.fromLTWH(wx, y, 1.3, 1.6),
            Paint()..color = lit ? const Color(0xFFFFDE96) : Colors.white.withValues(alpha: s.evening ? 0.06 : 0.35),
          );
        }
      }
      x += width + 1.2;
    }
  });
  s.island(const Color(0xFFE9CDAA), const Color(0xFFB98F63));
  s.box(Rect.fromLTRB(s.left + 4, g - 8, s.right - 7, g + 1.5), const Color(0xFFF6EFE6), top: 2.4, side: 3, r: 1.2);

  // Lights strung from post to post.
  final from = s.left + 9, to = s.right - 11;
  final spans = math.max(1, ((to - from) / 92).round());
  for (var i = 0; i <= spans; i++) {
    final x = from + (to - from) / spans * i;
    s.hang(Offset(x, s.back), depth: 0.4, reach: 0, () {
      s.shadow(Offset(x, s.back), 3);
      s.rect(Rect.fromLTRB(x - 0.8, g - 48, x + 0.8, s.back), Stage.darkWood, r: 0.6);
    });
  }
  s.fairyLights(g - 47, sag: 8, from: from, to: to);

  // A bench and a planter.
  s.prop(Offset(s.left + 28, s.mid + 1), () => s.bench(Offset(s.left + 28, s.mid + 1.5)));
  s.prop(Offset(s.left + 11, s.front), () {
    s.shadow(Offset(s.left + 12, s.front + 0.5), 8);
    s.box(Rect.fromLTRB(s.left + 5, s.front - 5, s.left + 17, s.front), _white, top: 2, side: 2);
    s.bush(Offset(s.left + 11, s.front - 5.6), s: 0.8);
  });

  // Cushions round a low table, a lantern on it.
  final table = s.right - 29;
  s.prop(Offset(s.right - 8, s.mid), depth: 0.6, () => s.plant(Offset(s.right - 9, s.mid), kind: 2, s: 1.2));
  s.prop(Offset(table, s.front - 1), () {
    s.soft(Rect.fromCenter(center: Offset(table - 13, s.front - 1.6), width: 10, height: 4.4), Stage.coral, r: 2.2);
    s.soft(Rect.fromCenter(center: Offset(table + 13, s.front - 1.6), width: 10, height: 4.4), Stage.teal, r: 2.2);
    s.table(Offset(table, s.front - 1), r: 8, height: 6, top: Stage.wood);
    s.lantern(Offset(table, s.front - 12.4), Stage.mustard, s: 0.8);
  });
}

void _station(Stage s) {
  final g = s.g;
  s.backdrop(_lavender, _warm);
  s.island(const Color(0xFFE3DFEE), const Color(0xFFA8A0C4));
  s.wall(const Color(0xFFF1E7DA), height: 56, skirting: const Color(0xFFD6C6B0));

  // Arches of iron and glass.
  for (final (i, x) in s.spread(46, inset: 28).indexed) {
    final f = Rect.fromLTRB(x - 17, g - 50, x + 17, g - 6);
    s.hang(Offset(x, g), depth: 0.2, () {
      final arch = Stage.arch(f);
      s.canvas.save();
      s.canvas.clipPath(arch);
      s.sky(f, seed: i);
      s.canvas.restore();
      final hub = Offset(x, f.top + 17);
      for (final angle in const [-1.05, -0.52, 0.0, 0.52, 1.05]) {
        s.line(hub, hub + Offset(math.sin(angle), -math.cos(angle)) * 17, Stage.slate, 0.6);
      }
      s.line(Offset(f.left, hub.dy), Offset(f.right, hub.dy), Stage.slate, 0.8);
      for (final dx in const [-8.5, 0.0, 8.5]) {
        s.line(Offset(x + dx, hub.dy), Offset(x + dx, f.bottom), Stage.slate, 0.6);
      }
      s.stroke(arch, Stage.slate, 1.4);
    });
  }

  // The rails, and the train waiting on them, humming.
  for (final y in [s.back + 0.8, s.back + 2.8]) {
    s.line(Offset(s.left + 4, y), Offset(s.right - 4, y), Stage.steel, 0.7);
  }
  s.rect(Rect.fromLTRB(s.left + 6, s.mid - 0.4, s.right - 6, s.mid + 0.8), Stage.mustard, r: 0.5);
  final wide = s.w >= 170;
  s.prop(
    Offset(s.left + 26, s.back + 3),
    depth: 0.5,
    reach: 50,
    () => s.train(Offset(s.left + 23 + s.wave(12) * 0.12, s.back + 3.2), length: wide ? 60 : 46, flip: true),
  );

  // The clock, the departures.
  final clock = wide ? s.right - 52.0 : s.right - 22.0;
  s.hang(Offset(clock, g - 42), depth: 0.4, reach: 30, () {
    s.line(Offset(clock, -300), Offset(clock, g - 48), Stage.slate, 0.7);
    s.clock(Offset(clock, g - 42), 5.4);
  });
  if (wide) {
    s.hang(Offset(s.right - 24, g - 48), depth: 0.4, () {
      for (final x in [s.right - 33.0, s.right - 15.0]) {
        s.line(Offset(x, -300), Offset(x, g - 56), Stage.slate, 0.6);
      }
      s.board(Rect.fromLTWH(s.right - 39, g - 56, 30, 15), live: true, frame: Stage.slate);
    });
  }

  // A bench, a case, a lamp.
  s.prop(Offset(s.right - 9, s.mid), () => s.streetLamp(Offset(s.right - 9, s.mid + 0.5), height: 33));
  s.prop(Offset(s.right - 27, s.mid + 3), () => s.bench(Offset(s.right - 27, s.mid + 3.5), width: 24));
  s.prop(Offset(s.right - 50, s.front + 1), () => s.suitcase(Offset(s.right - 50, s.front + 1), Stage.coral));
}

void _park(Stage s) {
  final g = s.g;
  s.backdrop(const Color(0xFFBDE6FF), const Color(0xFFF4FBE6), outdoors: true);
  _heavens(s, Offset(s.w * 0.8, g - 62), clouds: s.w > 250 ? 3 : 2, seed: 11, cloudsAt: g - 54);

  // Hills behind.
  s.hang(Offset(s.cx, g), depth: -0.5, reach: 0, () {
    for (final (i, x) in s.spread(70, inset: 0).indexed) {
      s.oval(Rect.fromCenter(center: Offset(x, g + 8), width: 100, height: i.isEven ? 50 : 38), i.isEven ? const Color(0xFFC6ECB9) : const Color(0xFFB4E3A8));
    }
  });
  s.island(const Color(0xFFA9DE8E), const Color(0xFFB48A5C));

  // A gravel path winding across, and a pond.
  s.canvas.save();
  s.canvas.clipRRect(RRect.fromRectAndRadius(s.floor, const Radius.circular(6)));
  s.stroke(
    Path()
      ..moveTo(s.left - 4, s.mid + 3)
      ..cubicTo(s.w * 0.3, s.mid - 6, s.w * 0.55, s.front + 6, s.right + 4, s.mid - 1),
    const Color(0xFFF3E6C4),
    6.5,
  );
  s.canvas.restore();
  if (s.w > 150) {
    final pond = Rect.fromCenter(center: Offset(s.w * 0.64, s.front - 0.6), width: 26, height: 6.4);
    s.oval(pond.inflate(0.8), const Color(0xFF8FCF7E));
    s.fill(Path()..addOval(pond), pond, const Color(0xFF9FDCFF), const Color(0xFF6CB6FF));
    final shine = s.run(4);
    s.canvas.drawOval(
      Rect.fromCenter(center: pond.center, width: 6 + shine * 12, height: 1.4 + shine * 2.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.4
        ..color = Colors.white.withValues(alpha: (1 - shine) * 0.8),
    );
  }

  // Trees in blossom at each end, a bench under one, a lamp, flowers.
  const blossom = Color(0xFFFFB3C7);
  final trees = [Offset(s.left + 15, s.back + 2), Offset(s.right - 16, s.back + 2)];
  if (s.w > 230) s.prop(Offset(s.w * 0.34, s.back + 1), depth: 0.4, () => s.tree(Offset(s.w * 0.34, s.back + 1), s: 0.8));
  if (s.w > 320) s.prop(Offset(s.w * 0.72, s.back + 1), depth: 0.4, () => s.tree(Offset(s.w * 0.72, s.back + 1), s: 0.76, leaf: const Color(0xFF7AD398)));
  s.prop(trees[0], depth: 0.5, () => s.tree(trees[0], leaf: blossom, blossom: true));
  s.prop(trees[1], depth: 0.5, () => s.tree(trees[1], s: 0.92, leaf: Stage.pink, blossom: true));
  s.prop(Offset(s.right - 37, s.back + 3), depth: 0.6, () => s.streetLamp(Offset(s.right - 37, s.back + 3), height: 29));
  s.prop(Offset(s.left + 40, s.mid + 2), () => s.bench(Offset(s.left + 40, s.mid + 2.5), width: 22));
  s.prop(Offset(s.right - 27, s.front), () => s.bush(Offset(s.right - 27, s.front + 0.5), s: 0.9));
  s.prop(Offset(s.left + 9, s.front), () => s.bush(Offset(s.left + 9, s.front + 1), s: 0.8, color: const Color(0xFF7AD398)));
  for (final (i, x) in s.spread(15, inset: 22).indexed) {
    final at = Offset(x + (Stage.rnd(i * 9) - 0.5) * 6, s.front + 1.6 - Stage.rnd(i * 9 + 1) * 3);
    final sway = s.wave(6, i * 0.31) * 0.5;
    s.prop(at, reach: 18, () {
      s.line(at, at + Offset(sway, -3.6), _leaf, 0.5);
      s.ball(at + Offset(sway, -4.2), 1.15, const [Stage.pink, Stage.mustard, Colors.white, Stage.coral][i % 4]);
    });
  }

  // Petals drifting down, and a butterfly.
  for (var i = 0; i < 10; i++) {
    final p = s.run(3, Stage.rnd(i * 4));
    final tree = trees[i % 2];
    final at = Offset(tree.dx + (Stage.rnd(i * 4 + 1) - 0.5) * 34 + math.sin((p + i) * 5) * 2.4 + p * 5, tree.dy - 40 + p * 48);
    s.canvas.save();
    s.canvas.translate(at.dx, at.dy);
    s.canvas.rotate(p * 9 + i);
    s.canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 1.7, height: 1),
      Paint()..color = Color.lerp(blossom, Colors.white, 0.4)!.withValues(alpha: math.sin(p * math.pi) * (s.evening ? 0.6 : 1)),
    );
    s.canvas.restore();
  }
  final turn = s.t * 2 * math.pi;
  final fly = Offset(s.cx - 18 + math.sin(turn * 2) * 14, g - 13 + math.sin(turn * 3) * 5);
  final flap = 0.3 + 0.7 * s.wave(48).abs();
  for (final d in const [-1.0, 1.0]) {
    s.canvas.drawOval(
      Rect.fromLTWH(fly.dx + (d < 0 ? -1.9 * flap : 0), fly.dy - 1.2, 1.9 * flap, 2.3),
      Paint()..color = s.c(d < 0 ? Stage.mustard : Stage.coral, 0.4),
    );
  }
}

void _clinic(Stage s) {
  final g = s.g;
  s.backdrop(const Color(0xFFE4F1FF), const Color(0xFFF2FBF4));
  s.island(const Color(0xFFDDF1EA), const Color(0xFF9FC8BA));
  s.wall(const Color(0xFFF1FAF6), skirting: const Color(0xFFCFE9DF));

  // Wood panelling behind the desk, and the sign.
  final panel = Rect.fromLTRB(s.wallLeft + 3, g - 36, s.left + 52, g - 1.1);
  s.hang(Offset(s.left + 26, g), depth: 0.2, reach: 0, () {
    s.fill(Path()..addRRect(RRect.fromRectAndRadius(panel, const Radius.circular(2))), panel, const Color(0xFFE8C49A), const Color(0xFFD9AE7E));
    for (var x = panel.left + 5; x < panel.right - 2; x += 5) {
      s.line(Offset(x, panel.top + 1.5), Offset(x, panel.bottom), const Color(0xFFC99A66), 0.4);
    }
    final sign = Rect.fromCenter(center: Offset(s.left + 27, g - 44.5), width: 10, height: 10);
    s.rect(sign.shift(const Offset(0.5, 0.8)), const Color(0xFFB7D6CC), r: 2.6);
    s.rect(sign, Colors.white, r: 2.6);
    s.rect(Rect.fromCenter(center: sign.center, width: 6.4, height: 2.2), Stage.teal, r: 0.6);
    s.rect(Rect.fromCenter(center: sign.center, width: 2.2, height: 6.4), Stage.teal, r: 0.6);
  });
  for (final (i, x) in s.spread(120, inset: 70).indexed) {
    s.hang(Offset(x + 10, g), depth: 0.2, () => s.window(Rect.fromLTWH(x - 4, g - 47, 28, 25), seed: i + 5));
  }
  s.hang(Offset(s.right - 18, g - 45), depth: 0.2, () => s.clock(Offset(s.right - 18, g - 45), 4.4));
  if (s.w > 200) {
    s.hang(Offset(s.right - 44, g - 42), depth: 0.2, () {
      s.picture(Rect.fromLTWH(s.right - 52, g - 48, 10, 12), Stage.wood, _white, kind: 1);
      s.picture(Rect.fromLTWH(s.right - 40, g - 48, 10, 12), Stage.wood, const Color(0xFFDFF4EC));
    });
  }

  // An indoor garden along the wall of a wide room.
  if (s.w > 200) {
    s.prop(Offset(s.cx, s.back), depth: 0.5, () {
      s.shadow(Offset(s.cx + 1, s.back + 0.5), 26);
      for (final (i, dx) in const [-15.0, -5.0, 5.0, 15.0].indexed) {
        s.plant(Offset(s.cx + dx, s.back - 4), s: 0.8, kind: i.isEven ? 2 : 1, pot: const Color(0xFF8A6A52));
      }
      s.box(Rect.fromLTRB(s.cx - 22, s.back - 6.4, s.cx + 22, s.back), Colors.white, top: 2.4, side: 2.4);
    });
  }

  // Reception.
  final desk = s.left + 7;
  s.prop(Offset(desk + 19, s.mid), () {
    s.shadow(Offset(desk + 21, s.mid + 0.6), 24);
    s.box(Rect.fromLTRB(desk, s.mid - 12.5, desk + 38, s.mid), Colors.white, top: 3.6, side: 3, topColor: const Color(0xFFBFEDE2));
    s.rect(Rect.fromLTRB(desk + 3, s.mid - 9.4, desk + 35, s.mid - 2.6), const Color(0xFFE8C49A), r: 1.2);
    s.monitor(Offset(desk + 11, s.mid - 14.4), s: 0.7);
    s.plant(Offset(desk + 30, s.mid - 14.2), s: 0.6, kind: 1, pot: Colors.white);
  });

  // The waiting corner.
  s.prop(Offset(s.right - 7, s.back), depth: 0.5, () => s.plant(Offset(s.right - 7, s.back + 0.5), s: 1.2, pot: Colors.white));
  s.prop(Offset(s.right - 25, s.mid + 1), () => s.seats(Offset(s.right - 25, s.mid + 1.5), 3, Stage.teal));
  s.prop(Offset(s.right - 51, s.front), () {
    s.table(Offset(s.right - 51, s.front), r: 5.4, height: 7, top: _white);
    s.rect(Rect.fromLTWH(s.right - 54.4, s.front - 8.2, 4.4, 1), Stage.coral, r: 0.3);
    s.rect(Rect.fromLTWH(s.right - 52, s.front - 7.4, 4.4, 1), Stage.purple, r: 0.3);
  });
}
