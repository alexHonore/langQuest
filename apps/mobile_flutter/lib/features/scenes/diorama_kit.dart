import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A little stage in soft 3D: an island floating in light, a back wall or a sky, and things standing on it.
///
/// Everything is drawn in code from a few primitives (a box with a top and a side, a ball, a cylinder, a pool of
/// shadow, a pool of light), so a scene can move (steam, lamps, clouds, a clock) and answer a touch (what stands
/// near a finger hops, the lamps flare). Soft edges are gradients, not blurs, so a frame stays cheap.
///
/// Units: the stage is [w] wide and [h] tall (at least [minWidth] by [minHeight]), whatever the widget's size; the floor's back edge is at
/// [g]. Scenes give daytime colours: [c] turns them to their evening shade, lights excepted.
class Stage {
  Stage(this.canvas, this.w, this.h, {required this.evening, required this.t, this.parallax = Offset.zero, this.poke = 1, this.pokeAt});

  final Canvas canvas;
  final double w;
  final double h;
  final bool evening;

  /// 0–1 through the slow loop of the place (24 s).
  final double t;

  /// −1 – 1 on both axes: the stage seen a little from the side, under a dragging finger.
  final Offset parallax;

  /// 0–1 since the last touch at [pokeAt] (1: long ago).
  final double poke;
  final Offset? pokeAt;

  static const loop = Duration(seconds: 24);

  /// The smallest stage: a picture is scaled so that it is at least this many units each way.
  static const minWidth = 108.0, minHeight = 90.0;

  /// What stands on the floor is drawn this much larger than it is measured, about its foot.
  static const _grow = 1.3;
  static const _night = Color(0xFF1C1842);
  static const _shade = Color(0xFF1B1640);

  static const purple = Color(0xFF6654E8);
  static const cream = Color(0xFFFFF6E6);
  static const wood = Color(0xFFD9A066);
  static const darkWood = Color(0xFFA8703F);
  static const teal = Color(0xFF45C4B0);
  static const coral = Color(0xFFFF8A73);
  static const mustard = Color(0xFFFFC857);
  static const pink = Color(0xFFFF9EB5);
  static const slate = Color(0xFF4A4468);
  static const steel = Color(0xFF8E8FA6);
  static const lampLight = Color(0xFFFFD98A);
  static const _books = [coral, mustard, teal, purple, pink, Color(0xFF6CB6FF), cream, Color(0xFF8DB255)];

  // ---- where things go ----

  double get left => 5;
  double get right => w - 5;
  double get cx => w / 2;

  /// The floor's back edge. A tall stage keeps its island low, with air above.
  double get g => h - floorDepth - 10 - (h - minHeight) * 0.22;

  /// Three rows on the floor, back to front.
  double get back => g + 4;
  double get mid => g + 10;
  double get front => g + 15.5;

  /// How far the floor comes toward us, and its top face.
  static const floorDepth = 19.0;
  Rect get floor => Rect.fromLTRB(left, g, right, g + floorDepth);

  /// Evenly spaced places across the stage, about [spacing] apart and [inset] from its ends: one in the middle of a
  /// narrow stage, more as it widens.
  List<double> spread(double spacing, {double inset = 20}) {
    final room = w - inset * 2;
    final n = math.max(1, (room / spacing).round());
    final step = room / n;
    return [for (var i = 0; i < n; i++) inset + step * (i + 0.5)];
  }

  // ---- time, light and colour ----

  /// A sine through the loop, [cycles] times (a whole number, so the loop closes).
  double wave(int cycles, [double phase = 0]) => math.sin((t * cycles + phase) * 2 * math.pi);

  /// 0–1, [cycles] times through the loop.
  double run(int cycles, [double phase = 0]) => (t * cycles + phase) % 1.0;

  /// A touch makes every lamp flare for a moment.
  double get flare => pokeAt == null ? 0 : (1 - poke) * (1 - poke);

  /// How strongly the lamps burn: softly by day, fully in the evening, breathing a little.
  double get lamp => ((evening ? 1.0 : 0.38) * (0.92 + 0.08 * wave(8)) + flare * 0.7).clamp(0.0, 1.6);

  /// A daytime colour as it is now ([keep] 1 leaves it alone: something lit from inside).
  Color c(Color day, [double keep = 0]) => evening ? Color.lerp(day, _night, 0.46 * (1 - keep))! : day;

  static Color lighter(Color color, double k) => Color.lerp(color, Colors.white, k)!;
  static Color darker(Color color, double k) => Color.lerp(color, _shade, k)!;

  /// A repeatable "random" number in 0–1 for [seed].
  static double rnd(int seed) {
    final x = math.sin(seed * 127.1 + 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  /// Even stops for a gradient given without any.
  static List<double>? _even(List<Color> colors, List<double>? stops) =>
      stops ?? (colors.length == 2 ? null : [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)]);

  Paint _down(Rect r, List<Color> colors, [List<double>? stops]) =>
      Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, colors, _even(colors, stops));
  Paint _across(Rect r, List<Color> colors, [List<double>? stops]) =>
      Paint()..shader = ui.Gradient.linear(r.centerLeft, r.centerRight, colors, _even(colors, stops));
  Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..color = color;

  /// Draws one thing that stands on the floor at [base]: it slides a little with the parallax of its [depth], and
  /// hops when a touch lands near it.
  void prop(Offset base, VoidCallback draw, {double depth = 1, double reach = 44}) => _placed(base, draw, depth, reach, _grow);

  /// Draws one thing that hangs: on the wall, from above, or in the sky.
  void hang(Offset base, VoidCallback draw, {double depth = 0.2, double reach = 36}) => _placed(base, draw, depth, reach, 1);

  void _placed(Offset base, VoidCallback draw, double depth, double reach, double grow) {
    canvas.save();
    canvas.translate(parallax.dx * depth * 1.6, parallax.dy * depth * 0.5);
    var lift = 0.0, squash = 0.0;
    final at = pokeAt;
    if (at != null && poke < 1) {
      final d = (base - at).distance;
      if (d < reach) {
        final near = (1 - d / reach) * (1 - d / reach);
        // What is further away answers a moment later; two bounces, the second smaller.
        final time = (poke * 1.25 - d / reach * 0.25).clamp(0.0, 1.0);
        lift = math.sin(time * 2 * math.pi).abs() * (1 - time) * (1 - time) * 6.5 * near;
        squash = math.sin(time * 4 * math.pi) * (1 - time) * 0.07 * near;
      }
    }
    if (grow != 1 || lift != 0 || squash != 0) {
      canvas.translate(base.dx, base.dy - lift);
      canvas.scale(grow * (1 - squash), grow * (1 + squash));
      canvas.translate(-base.dx, -base.dy);
    }
    draw();
    canvas.restore();
  }

  // ---- light and shade ----

  /// The shadow of something on the floor.
  void shadow(Offset at, double rx, {double? ry, double o = 0.26}) => _pool(at, rx, ry ?? rx * 0.28, _shade, evening ? o * 1.25 : o);

  /// A pool of light.
  void glow(Offset at, double r, Color color, {double o = 0.5, double? ry}) => _pool(at, r, ry ?? r, color, o.clamp(0.0, 1.0));

  void _pool(Offset at, double rx, double ry, Color color, double o) {
    if (o <= 0.01 || rx <= 0) return;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(1, ry / rx);
    canvas.drawCircle(
      Offset.zero,
      rx,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          rx,
          [color.withValues(alpha: o), color.withValues(alpha: o * 0.42), color.withValues(alpha: 0)],
          const [0, 0.55, 1],
        ),
    );
    canvas.restore();
  }

  // ---- solids ----

  /// A box seen a little from above and from the left: a front, a lighter top, a darker right side.
  void box(Rect f, Color color, {double top = 3, double side = 3, double r = 1.4, Color? topColor}) {
    final base = c(color);
    if (side > 0) {
      canvas.drawPath(
        Path()
          ..moveTo(f.right - r, f.top)
          ..lineTo(f.right + side, f.top - top)
          ..lineTo(f.right + side, f.bottom - top)
          ..lineTo(f.right - r, f.bottom)
          ..close(),
        Paint()..color = darker(base, 0.26),
      );
    }
    if (top > 0) {
      canvas.drawPath(
        Path()
          ..moveTo(f.left + r * 0.4, f.top + r)
          ..lineTo(f.left + side, f.top - top)
          ..lineTo(f.right + side, f.top - top)
          ..lineTo(f.right - r * 0.4, f.top + r)
          ..close(),
        Paint()..color = topColor == null ? lighter(base, 0.3) : c(topColor),
      );
    }
    canvas.drawRRect(RRect.fromRectAndRadius(f, Radius.circular(r)), _down(f, [lighter(base, 0.1), darker(base, 0.1)]));
  }

  /// A soft, rounded slab of colour: a cushion, a seat, a pill.
  void soft(Rect f, Color color, {double? r, bool raw = false}) {
    final base = raw ? color : c(color);
    canvas.drawRRect(
      RRect.fromRectAndRadius(f, Radius.circular(r ?? math.min(f.width, f.height) / 2)),
      Paint()..shader = ui.Gradient.linear(f.topLeft, f.bottomRight, [lighter(base, 0.22), base, darker(base, 0.2)], const [0, 0.45, 1]),
    );
  }

  /// A ball lit from the upper left.
  void ball(Offset at, double r, Color color, {bool raw = false}) {
    final base = raw ? color : c(color);
    canvas.drawCircle(
      at,
      r,
      Paint()..shader = ui.Gradient.radial(at + Offset(-r * 0.35, -r * 0.4), r * 1.4, [lighter(base, 0.42), base, darker(base, 0.3)], const [0, 0.5, 1]),
    );
  }

  /// An upright cylinder standing in [f], with its top showing.
  void cyl(Rect f, Color color, {double? cap, Color? capColor}) {
    final base = c(color);
    final e = cap ?? f.width * 0.16;
    final paint = _across(f, [lighter(base, 0.26), base, darker(base, 0.28)], const [0, 0.45, 1]);
    canvas.drawRect(Rect.fromLTRB(f.left, f.top, f.right, f.bottom - e), paint);
    canvas.drawOval(Rect.fromLTRB(f.left, f.bottom - e * 2, f.right, f.bottom), paint);
    canvas.drawOval(Rect.fromLTRB(f.left, f.top - e, f.right, f.top + e), Paint()..color = capColor == null ? lighter(base, 0.34) : c(capColor));
  }

  void line(Offset a, Offset b, Color color, double width) => canvas.drawLine(a, b, _stroke(c(color), width));

  // ---- the set ----

  /// What is behind the island: a wash of light by day, a deep sky with stars in the evening.
  void backdrop(Color top, Color bottom, {bool outdoors = false}) {
    final all = Rect.fromLTWH(0, 0, w, h);
    final colors = evening
        ? (outdoors ? const [Color(0xFF1A1740), Color(0xFF3A2B68), Color(0xFF75507F)] : const [Color(0xFF171433), Color(0xFF2A2152), Color(0xFF3D2E69)])
        : [top, Color.lerp(top, bottom, 0.55)!, bottom];
    canvas.drawRect(all, _down(all, colors, const [0, 0.55, 1]));
    canvas.save();
    canvas.translate(-parallax.dx * 2.4, -parallax.dy * 0.8);
    if (evening) stars(Rect.fromLTWH(0, 0, w, g - 16), (w / (outdoors ? 9 : 16)).round());
    if (!outdoors) glow(Offset(w * 0.82, h * 0.1), 62, evening ? const Color(0xFF8E7BFF) : const Color(0xFFFFE3A6), o: evening ? 0.26 : 0.62);
    canvas.restore();
  }

  void stars(Rect area, int n, {int seed = 0}) {
    for (var i = 0; i < n; i++) {
      final at = Offset(area.left + rnd(i * 3 + seed) * area.width, area.top + rnd(i * 3 + 1 + seed) * area.height);
      final twinkle = 0.55 + 0.45 * wave(4 + i % 3, rnd(i * 3 + 2 + seed));
      canvas.drawCircle(at, 0.45 + rnd(i + 40 + seed) * 0.5, Paint()..color = Colors.white.withValues(alpha: 0.8 * twinkle));
    }
  }

  /// The sun by day, the moon in the evening.
  void sunMoon(Offset at, double r) {
    if (evening) {
      glow(at, r * 3.4, const Color(0xFFBFB4FF), o: 0.42);
      ball(at, r, const Color(0xFFF3EEFF), raw: true);
      canvas.drawCircle(at + Offset(r * 0.3, -r * 0.2), r * 0.2, Paint()..color = const Color(0x33776BB8));
      canvas.drawCircle(at + Offset(-r * 0.3, r * 0.35), r * 0.14, Paint()..color = const Color(0x33776BB8));
    } else {
      glow(at, r * 3.6, const Color(0xFFFFE28A), o: 0.62 + 0.06 * wave(6));
      ball(at, r, const Color(0xFFFFD25E), raw: true);
    }
  }

  void cloud(Offset at, double s) {
    final paint = Paint()..color = evening ? const Color(0xFF4E4384) : Colors.white;
    for (final (dx, dy, r) in const [(-6.0, 1.0, 4.2), (-1.5, -1.6, 5.6), (4.5, 0.4, 4.7), (9.0, 1.8, 3.2)]) {
      canvas.drawCircle(at + Offset(dx, dy) * s, r * s, paint);
    }
    canvas.drawRRect(RRect.fromLTRBR(at.dx - 9.6 * s, at.dy + 1 * s, at.dx + 11.8 * s, at.dy + 5 * s, Radius.circular(2.5 * s)), paint);
  }

  /// Clouds crossing the sky once in the loop.
  void clouds(double y, {int n = 2, double s = 1, int seed = 0, double from = 0, double? to}) {
    final span = (to ?? w) - from + 50;
    for (var i = 0; i < n; i++) {
      final x = from - 25 + ((rnd(seed + i * 5) + t) % 1.0) * span;
      cloud(Offset(x, y + (rnd(seed + i * 5 + 1) - 0.5) * 12), s * (0.75 + rnd(seed + i * 5 + 2) * 0.5));
    }
  }

  /// The island everything stands on, floating over its own shadow.
  void island(Color top, Color side) {
    const depth = floorDepth, thick = 6.5;
    shadow(Offset(cx, g + depth + thick + 3.4), (right - left) * 0.5, ry: 4.2, o: 0.3);
    final under = RRect.fromLTRBR(left, g + 4, right, g + depth + thick, const Radius.circular(6));
    canvas.drawRRect(under, Paint()..shader = ui.Gradient.linear(Offset(0, g + depth - 2), Offset(0, g + depth + thick), [c(side), darker(c(side), 0.28)]));
    final face = RRect.fromLTRBR(left, g, right, g + depth, const Radius.circular(6));
    canvas.drawRRect(face, Paint()..shader = ui.Gradient.linear(Offset(0, g), Offset(0, g + depth), [lighter(c(top), 0.16), c(top)]));
    // Light catching the front edge.
    canvas.drawLine(Offset(left + 5, g + depth - 0.5), Offset(right - 5, g + depth - 0.5), _stroke(Colors.white.withValues(alpha: evening ? 0.1 : 0.4), 0.7));
  }

  double get wallLeft => left + 4;
  double get wallRight => right - 7;

  /// The back wall of a room, standing at the back of the island.
  void wall(Color color, {double height = 52, Color? skirting, Color? dado, double dadoHeight = 16}) {
    final f = Rect.fromLTRB(wallLeft, g - height, wallRight, g + 1.5);
    box(f, color, top: 3, side: 3, r: 3);
    if (dado != null) canvas.drawRect(Rect.fromLTRB(f.left, f.bottom - dadoHeight, f.right, f.bottom), _down(f, [c(dado), darker(c(dado), 0.1)]));
    if (skirting != null) canvas.drawRect(Rect.fromLTRB(f.left, f.bottom - 2.6, f.right, f.bottom), Paint()..color = c(skirting));
    // Where the wall meets the floor.
    final foot = Rect.fromLTRB(f.left, f.bottom, f.right + 3, f.bottom + 3);
    canvas.drawRect(foot, _down(foot, [_shade.withValues(alpha: 0.2), _shade.withValues(alpha: 0)]));
  }

  /// The sky through an opening (clip first): sun or moon, a drifting cloud or stars.
  void sky(Rect f, {int seed = 0, bool sun = true}) {
    canvas.drawRect(f, _down(f, evening ? const [Color(0xFF2B2463), Color(0xFF5E428F)] : const [Color(0xFF8FD0FF), Color(0xFFDDF3FF)]));
    final r = math.min(f.width, f.height) * 0.13;
    if (evening) stars(f, 5, seed: seed + 9);
    if (sun) sunMoon(Offset(f.left + f.width * 0.74, f.top + f.height * 0.3), r);
    final x = f.left - 12 + ((rnd(seed) + t) % 1.0) * (f.width + 24);
    cloud(Offset(x, f.top + f.height * 0.62), math.min(f.width, f.height) * 0.028);
  }

  /// A window in the wall, with daylight falling from it onto the floor.
  void window(Rect f, {int seed = 0, bool cross = true, Color frame = const Color(0xFFFFFBF2), Color? curtains}) {
    final wood = c(frame);
    canvas.drawRRect(RRect.fromRectAndRadius(f.inflate(1.7), const Radius.circular(3.2)), Paint()..color = darker(wood, 0.14));
    canvas.drawRRect(RRect.fromRectAndRadius(f.inflate(1.3), const Radius.circular(3)), Paint()..color = wood);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(f, const Radius.circular(1.8)));
    sky(f, seed: seed);
    canvas.restore();
    if (cross) {
      canvas.drawLine(f.topCenter, f.bottomCenter, _stroke(wood, 1));
      canvas.drawLine(f.centerLeft, f.centerRight, _stroke(wood, 1));
    }
    if (curtains != null) {
      final sway = wave(4, seed * 0.3) * 0.5;
      for (final left in [true, false]) {
        final x = left ? f.left - 2.2 : f.right + 2.2;
        final d = left ? 1.0 : -1.0;
        canvas.drawPath(
          Path()
            ..moveTo(x, f.top - 2)
            ..lineTo(x + d * 8, f.top - 2)
            ..quadraticBezierTo(x + d * (7 + sway), f.center.dy, x + d * (3.4 + sway), f.bottom + 3)
            ..lineTo(x, f.bottom + 3)
            ..close(),
          _across(Rect.fromLTWH(math.min(x, x + d * 8), f.top, 8, f.height), [lighter(c(curtains), 0.2), c(curtains), darker(c(curtains), 0.12)]),
        );
      }
      soft(Rect.fromLTRB(f.left - 4, f.top - 3.6, f.right + 4, f.top - 2), slate);
    } else {
      box(Rect.fromLTRB(f.left - 2.6, f.bottom + 1.3, f.right + 2.6, f.bottom + 2.9), frame, top: 1, side: 1, r: 0.4);
    }
    if (!evening) {
      // Daylight on the floor.
      final spill = Path()
        ..moveTo(f.left + 2, g + 1.5)
        ..lineTo(f.right + 2, g + 1.5)
        ..lineTo(f.right + 15, g + 18)
        ..lineTo(f.left + 11, g + 18)
        ..close();
      canvas.drawPath(
        spill,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, g + 1.5), Offset(0, g + 18), [Colors.white.withValues(alpha: 0.34), Colors.white.withValues(alpha: 0.04)]),
      );
    }
  }

  /// An opening with a round top.
  static Path arch(Rect f) => Path()
    ..moveTo(f.left, f.bottom)
    ..lineTo(f.left, f.top + f.width / 2)
    ..arcToPoint(Offset(f.right, f.top + f.width / 2), radius: Radius.circular(f.width / 2))
    ..lineTo(f.right, f.bottom)
    ..close();

  /// A picture on the wall.
  void picture(Rect f, Color frame, Color art, {int kind = 0}) {
    canvas.drawRRect(RRect.fromRectAndRadius(f.shift(const Offset(0.5, 0.8)), const Radius.circular(1)), Paint()..color = _shade.withValues(alpha: 0.16));
    canvas.drawRRect(RRect.fromRectAndRadius(f, const Radius.circular(1)), Paint()..color = c(frame));
    final inner = f.deflate(1.3);
    canvas.drawRect(inner, Paint()..color = c(art));
    canvas.save();
    canvas.clipRect(inner);
    if (kind == 0) {
      canvas.drawCircle(Offset(inner.left + inner.width * 0.3, inner.bottom + inner.height * 0.25), inner.width * 0.5, Paint()..color = c(teal));
      canvas.drawCircle(
        Offset(inner.right - inner.width * 0.1, inner.bottom + inner.height * 0.3),
        inner.width * 0.45,
        Paint()..color = c(const Color(0xFF8DB255)),
      );
      canvas.drawCircle(Offset(inner.right - inner.width * 0.28, inner.top + inner.height * 0.32), inner.width * 0.11, Paint()..color = c(mustard));
    } else {
      canvas.drawCircle(inner.center + Offset(-inner.width * 0.12, inner.height * 0.08), inner.width * 0.26, Paint()..color = c(coral));
      canvas.drawRect(
        Rect.fromLTWH(inner.center.dx, inner.top + inner.height * 0.2, inner.width * 0.32, inner.height * 0.5),
        Paint()..color = c(purple).withValues(alpha: 0.8),
      );
    }
    canvas.restore();
  }

  /// A shelf on the wall with a row of things on it.
  void shelf(Offset at, double width, List<Color> things) {
    var x = at.dx + 2.4;
    for (final (i, color) in things.indexed) {
      final tall = i.isOdd ? 1.2 : 0.0;
      cyl(Rect.fromLTRB(x, at.dy - 5.6 - tall, x + 3.6, at.dy - 0.6), color);
      x += 5.6;
    }
    box(Rect.fromLTWH(at.dx, at.dy, width, 1.6), wood, top: 1.6, side: 1.4, r: 0.4);
  }

  /// A board of lines: a menu, or departures that change now and then.
  void board(Rect f, {int rows = 3, bool live = false, Color frame = wood}) {
    canvas.drawRRect(RRect.fromRectAndRadius(f.inflate(1.1), const Radius.circular(2.4)), Paint()..color = c(frame));
    canvas.drawRRect(RRect.fromRectAndRadius(f, const Radius.circular(1.6)), Paint()..color = c(const Color(0xFF373154), 0.5));
    final step = f.height / (rows + 0.6);
    for (var i = 0; i < rows; i++) {
      final y = f.top + step * (i + 0.8);
      final turn = live ? (t * 8 + i * 0.37).floor() : 0;
      final length = (f.width - 8) * (0.4 + 0.6 * rnd(i * 7 + turn * 13));
      final ink = live ? const Color(0xFFFFD98A) : Colors.white;
      canvas.drawLine(Offset(f.left + 2.6, y), Offset(f.left + 2.6 + length, y), _stroke(ink.withValues(alpha: 0.9), 1.15));
      if (live) canvas.drawCircle(Offset(f.right - 2.6, y), 0.75, Paint()..color = rnd(i + turn) > 0.3 ? const Color(0xFF7FE0A8) : coral);
    }
  }

  /// A clock whose second hand goes round.
  void clock(Offset at, double r) {
    canvas.drawCircle(at + const Offset(0.5, 0.9), r + 1.1, Paint()..color = _shade.withValues(alpha: 0.18));
    canvas.drawCircle(at, r + 1.1, Paint()..color = c(slate));
    if (evening) glow(at, r * 2.6, lampLight, o: 0.35);
    canvas.drawCircle(at, r, Paint()..color = evening ? const Color(0xFFFFF1C9) : const Color(0xFFFFFDF7));
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      canvas.drawCircle(at + Offset(math.sin(a), -math.cos(a)) * (r * 0.8), i % 3 == 0 ? r * 0.08 : r * 0.045, Paint()..color = const Color(0xFF4A4468));
    }
    void hand(double angle, double length, double width, Color color) =>
        canvas.drawLine(at, at + Offset(math.sin(angle), -math.cos(angle)) * (r * length), _stroke(color, width));
    hand(-1.05, 0.5, r * 0.16, const Color(0xFF2E2A4A));
    hand(0.62, 0.72, r * 0.12, const Color(0xFF2E2A4A));
    hand(t * 2 * math.pi, 0.8, r * 0.06, const Color(0xFFE5543B));
    canvas.drawCircle(at, r * 0.1, Paint()..color = const Color(0xFF2E2A4A));
  }

  // ---- lights ----

  /// A lamp hanging from above; [swing] moves it aside on its cord.
  void pendant(double hook, double y, Color color, {double s = 1, double swing = 0}) {
    final x = hook + swing;
    canvas.drawLine(
      Offset(hook, -300),
      Offset(x, y - 6 * s),
      Paint()
        ..color = c(slate)
        ..strokeWidth = 0.55,
    );
    glow(Offset(x, y + 4 * s), 17 * s, lampLight, o: 0.5 * lamp);
    final shade = Path()
      ..moveTo(x - 6 * s, y)
      ..quadraticBezierTo(x - 5.6 * s, y - 7 * s, x, y - 7.4 * s)
      ..quadraticBezierTo(x + 5.6 * s, y - 7 * s, x + 6 * s, y)
      ..close();
    final base = c(color, 0.3);
    canvas.drawPath(shade, _across(Rect.fromLTWH(x - 6 * s, y - 8 * s, 12 * s, 8 * s), [lighter(base, 0.3), base, darker(base, 0.25)], const [0, 0.5, 1]));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: 12 * s, height: 2.4 * s),
      Paint()..color = Color.lerp(const Color(0xFFFFF7DD), lampLight, 0.4)!,
    );
  }

  /// A standing lamp.
  void floorLamp(Offset at, {double height = 34, Color color = mustard}) {
    shadow(at, 4);
    canvas.drawRRect(RRect.fromLTRBR(at.dx - 0.6, at.dy - height, at.dx + 0.6, at.dy, const Radius.circular(0.6)), Paint()..color = c(slate));
    canvas.drawOval(Rect.fromCenter(center: at, width: 7, height: 2), Paint()..color = c(slate));
    final top = Offset(at.dx, at.dy - height);
    glow(top + const Offset(0, 3), 22, lampLight, o: 0.5 * lamp);
    final base = c(color, 0.5);
    canvas.drawPath(
      Path()
        ..moveTo(top.dx - 3.2, top.dy - 4)
        ..lineTo(top.dx + 3.2, top.dy - 4)
        ..lineTo(top.dx + 5.8, top.dy + 4)
        ..lineTo(top.dx - 5.8, top.dy + 4)
        ..close(),
      _across(Rect.fromLTWH(top.dx - 6, top.dy - 4, 12, 8), [lighter(base, 0.35), base, darker(base, 0.15)]),
    );
  }

  /// A lamp post.
  void streetLamp(Offset at, {double height = 34}) {
    shadow(at, 3.6);
    final pole = c(const Color(0xFF3F3A5C));
    canvas.drawRRect(RRect.fromLTRBR(at.dx - 0.8, at.dy - height, at.dx + 0.8, at.dy, const Radius.circular(0.8)), Paint()..color = pole);
    canvas.drawRRect(RRect.fromLTRBR(at.dx - 2, at.dy - 2.6, at.dx + 2, at.dy, const Radius.circular(1)), Paint()..color = pole);
    final head = Offset(at.dx, at.dy - height - 2.2);
    glow(head, 17, lampLight, o: 0.62 * lamp);
    ball(head, 2.9, evening ? const Color(0xFFFFE9B0) : const Color(0xFFFFF8E6), raw: true);
    canvas.drawRRect(RRect.fromLTRBR(head.dx - 3.3, head.dy - 3.8, head.dx + 3.3, head.dy - 2.5, const Radius.circular(0.6)), Paint()..color = pole);
  }

  /// A paper lantern, lit from inside.
  void lantern(Offset at, Color color, {double s = 1}) {
    glow(at, 10 * s, color, o: 0.5 * lamp);
    final body = Rect.fromCenter(center: at, width: 7.4 * s, height: 8.6 * s);
    final lit = c(color, 0.75);
    canvas.drawOval(
      body,
      Paint()..shader = ui.Gradient.radial(at + Offset(-1.4 * s, -2 * s), 6.4 * s, [lighter(lit, 0.55), lit, darker(lit, 0.22)], const [0, 0.55, 1]),
    );
    canvas.drawOval(Rect.fromCenter(center: at, width: 3.3 * s, height: 8.6 * s), _stroke(darker(lit, 0.3).withValues(alpha: 0.55), 0.35 * s));
    for (final dy in const [-4.6, 4.6]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: at + Offset(0, dy * s), width: 3.8 * s, height: 1.3 * s), Radius.circular(0.5 * s)),
        Paint()..color = c(slate),
      );
    }
    canvas.drawLine(at + Offset(0, 5.2 * s), at + Offset(0, 8.2 * s), _stroke(c(mustard, 0.5), 0.6 * s));
  }

  /// A cord strung across from [from] to [to], sagging between its posts; [hang] draws what hangs at each place.
  void garland(double y, double sag, double spacing, void Function(Offset at, int i) hang, {double? from, double? to, double span = 92}) {
    final x0 = from ?? left + 2, x1 = to ?? right - 2;
    final spans = math.max(1, ((x1 - x0) / span).round());
    final width = (x1 - x0) / spans;
    double drop(double x) {
      final u = ((x - x0) / width) % 1.0;
      return y + sag * 4 * u * (1 - u);
    }

    final cord = Path()..moveTo(x0, y);
    for (var i = 0; i < spans; i++) {
      cord.quadraticBezierTo(x0 + width * (i + 0.5), y + sag * 2, x0 + width * (i + 1), y);
    }
    canvas.drawPath(cord, _stroke(c(slate), 0.5));
    final n = ((x1 - x0) / spacing).floor();
    final step = (x1 - x0) / n;
    for (var i = 0; i < n; i++) {
      final x = x0 + step * (i + 0.5);
      hang(Offset(x, drop(x)), i);
    }
  }

  /// Little coloured lights on a string.
  void fairyLights(double y, {double sag = 7, double? from, double? to}) {
    garland(y, sag, 8, from: from, to: to, (at, i) {
      final color = const [Color(0xFFFFD25E), coral, Color(0xFF7FE0CF), pink][i % 4];
      final twinkle = 0.62 + 0.38 * wave(6, i * 0.23);
      glow(at + const Offset(0, 1.3), 4.8, color, o: (evening ? 0.6 : 0.28) * twinkle + flare * 0.4);
      canvas.drawCircle(at + const Offset(0, 1.3), 1.15, Paint()..color = lighter(color, evening ? 0.35 : 0.1));
    });
  }

  /// A candle whose flame flickers.
  void candle(Offset at, {double s = 1}) {
    cyl(Rect.fromLTRB(at.dx - 1 * s, at.dy - 5 * s, at.dx + 1 * s, at.dy), cream, cap: 0.4 * s);
    final flicker = 1 + 0.14 * wave(36, at.dx * 0.07);
    final tip = Offset(at.dx + wave(24, at.dx * 0.03) * 0.35 * s, at.dy - 5.6 * s - 3.8 * s * flicker);
    glow(Offset(at.dx, at.dy - 7 * s), 10 * s, const Color(0xFFFFC46B), o: (evening ? 0.65 : 0.34) * flicker + flare * 0.3);
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - 1.1 * s, at.dy - 6.2 * s)
        ..quadraticBezierTo(at.dx - 1.5 * s, at.dy - 8 * s, tip.dx, tip.dy)
        ..quadraticBezierTo(at.dx + 1.5 * s, at.dy - 8 * s, at.dx + 1.1 * s, at.dy - 6.2 * s)
        ..quadraticBezierTo(at.dx, at.dy - 5.2 * s, at.dx - 1.1 * s, at.dy - 6.2 * s)
        ..close(),
      Paint()..shader = ui.Gradient.linear(tip, Offset(at.dx, at.dy - 5.4 * s), const [Color(0xFFFFF6C2), Color(0xFFFFA63D)]),
    );
  }

  // ---- green things ----

  /// A plant in a pot: 0 leafy, 1 a round bush, 2 tall blades.
  void plant(Offset at, {double s = 1, int kind = 0, Color pot = const Color(0xFFE9A27C)}) {
    shadow(at + const Offset(0, 0.4), 5.6 * s);
    final crown = Offset(at.dx, at.dy - 8 * s);
    final sway = wave(6, at.dx * 0.011) * 0.06;
    const greens = [Color(0xFF3F9E69), Color(0xFF58BD80), Color(0xFF7AD398)];
    if (kind == 1) {
      ball(crown + Offset(-3.6 * s, -3 * s), 4.6 * s, greens[0]);
      ball(crown + Offset(3.6 * s, -3.4 * s), 4.4 * s, greens[1]);
      ball(crown + Offset(wave(6, at.dx * 0.011) * 0.3, -6.6 * s), 4.8 * s, greens[2]);
    } else {
      final n = kind == 2 ? 5 : 6;
      for (var i = 0; i < n; i++) {
        final spread = kind == 2 ? 0.26 : 0.5;
        final angle = (i - (n - 1) / 2) * spread + sway * (1 + i * 0.15);
        final length = (kind == 2 ? 17 : 11.5) * s * (0.8 + 0.2 * rnd(i + at.dx.round()));
        canvas.save();
        canvas.translate(crown.dx, crown.dy + 1.5 * s);
        canvas.rotate(angle);
        final leaf = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-(kind == 2 ? 1.6 : 3.2) * s, -length * 0.55, 0, -length)
          ..quadraticBezierTo((kind == 2 ? 1.6 : 3.2) * s, -length * 0.55, 0, 0)
          ..close();
        final green = c(greens[i % 3]);
        canvas.drawPath(
          leaf,
          Paint()..shader = ui.Gradient.linear(Offset(-3 * s, 0), Offset(3 * s, 0), [lighter(green, 0.25), green, darker(green, 0.2)], const [0, 0.5, 1]),
        );
        canvas.restore();
      }
    }
    final clay = c(pot);
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - 4.4 * s, at.dy - 8 * s)
        ..lineTo(at.dx + 4.4 * s, at.dy - 8 * s)
        ..lineTo(at.dx + 3.2 * s, at.dy - 0.6 * s)
        ..quadraticBezierTo(at.dx, at.dy + 0.6 * s, at.dx - 3.2 * s, at.dy - 0.6 * s)
        ..close(),
      _across(Rect.fromLTWH(at.dx - 4.4 * s, at.dy - 8 * s, 8.8 * s, 8 * s), [lighter(clay, 0.25), clay, darker(clay, 0.25)], const [0, 0.45, 1]),
    );
    soft(Rect.fromCenter(center: Offset(at.dx, at.dy - 8 * s), width: 10 * s, height: 2 * s), lighter(pot, 0.12));
  }

  /// A bush growing from the ground.
  void bush(Offset at, {double s = 1, Color color = const Color(0xFF58BD80)}) {
    shadow(at, 7 * s);
    final sway = wave(6, at.dx * 0.013) * 0.3;
    ball(at + Offset(-4 * s, -3 * s), 4.4 * s, darker(color, 0.1));
    ball(at + Offset(4.2 * s, -3.2 * s), 4.2 * s, color);
    ball(at + Offset(sway, -5.6 * s), 5 * s, lighter(color, 0.14));
  }

  /// A tree whose crown sways.
  void tree(Offset at, {double s = 1, Color leaf = const Color(0xFF5BBF7F), bool blossom = false}) {
    shadow(at, 10 * s);
    final sway = wave(4, at.dx * 0.017) * 0.9 * s;
    final bark = c(const Color(0xFF9A6B4B));
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - 2.2 * s, at.dy)
        ..quadraticBezierTo(at.dx - 1 * s, at.dy - 10 * s, at.dx - 1.3 * s + sway * 0.3, at.dy - 21 * s)
        ..lineTo(at.dx + 1.3 * s + sway * 0.3, at.dy - 21 * s)
        ..quadraticBezierTo(at.dx + 1 * s, at.dy - 10 * s, at.dx + 2.2 * s, at.dy)
        ..close(),
      _across(Rect.fromLTWH(at.dx - 2.2 * s, at.dy - 21 * s, 4.4 * s, 21 * s), [lighter(bark, 0.2), darker(bark, 0.2)]),
    );
    final top = Offset(at.dx + sway, at.dy - 27 * s);
    ball(top + Offset(-6.4 * s, 3.2 * s), 7.4 * s, darker(leaf, 0.08));
    ball(top + Offset(6.6 * s, 2.6 * s), 7 * s, leaf);
    ball(top + Offset(0, -3.6 * s), 9 * s, lighter(leaf, 0.12));
    if (blossom) {
      for (var i = 0; i < 7; i++) {
        final at2 = top + Offset((rnd(i * 2 + at.dx.round()) - 0.5) * 22 * s, (rnd(i * 2 + 1 + at.dx.round()) - 0.6) * 15 * s);
        canvas.drawCircle(at2, 1.1 * s, Paint()..color = Colors.white.withValues(alpha: evening ? 0.4 : 0.8));
      }
    }
  }

  // ---- furniture ----

  /// A round table; things on it go at `at.dy - height - 0.6`.
  void table(Offset at, {double r = 11, double height = 13, Color top = cream, Color leg = slate}) {
    shadow(at, r * 0.9);
    canvas.drawOval(Rect.fromCenter(center: at, width: r, height: r * 0.26), Paint()..color = c(leg));
    cyl(Rect.fromLTRB(at.dx - 1.1, at.dy - height, at.dx + 1.1, at.dy), leg, cap: 0.3);
    final high = Offset(at.dx, at.dy - height);
    final face = c(top);
    canvas.drawOval(Rect.fromCenter(center: high + const Offset(0, 1.5), width: r * 2, height: r * 0.62), Paint()..color = darker(face, 0.24));
    final oval = Rect.fromCenter(center: high, width: r * 2, height: r * 0.62);
    canvas.drawOval(oval, _across(oval, [lighter(face, 0.3), face, darker(face, 0.06)]));
  }

  /// A table under a white cloth.
  void clothTable(Offset at, {double r = 11, double height = 12}) {
    shadow(at, r);
    final cloth = c(const Color(0xFFFFFDF7));
    final high = at.dy - height;
    final drape = Path()
      ..moveTo(at.dx - r, high)
      ..lineTo(at.dx - r - 1.5, at.dy - 3.5)
      ..quadraticBezierTo(at.dx - r * 0.6, at.dy - 1.6, at.dx - r * 0.3, at.dy - 3)
      ..quadraticBezierTo(at.dx, at.dy - 1.2, at.dx + r * 0.3, at.dy - 3)
      ..quadraticBezierTo(at.dx + r * 0.6, at.dy - 1.6, at.dx + r + 1.5, at.dy - 3.5)
      ..lineTo(at.dx + r, high)
      ..close();
    canvas.drawPath(
      drape,
      _across(Rect.fromLTWH(at.dx - r - 1.5, high, r * 2 + 3, height), [cloth, darker(cloth, 0.06), darker(cloth, 0.2)], const [0, 0.5, 1]),
    );
    canvas.drawOval(Rect.fromCenter(center: Offset(at.dx, high), width: r * 2, height: r * 0.6), Paint()..color = lighter(cloth, 0.5));
  }

  /// A cup; a hot one steams.
  void cup(Offset at, {Color color = Colors.white, double s = 1, bool hot = true}) {
    canvas.drawArc(
      Rect.fromCenter(center: at + Offset(2.6 * s, -2.2 * s), width: 3 * s, height: 2.8 * s),
      -1.4,
      2.8,
      false,
      _stroke(darker(c(color), 0.12), 0.8 * s),
    );
    cyl(Rect.fromLTRB(at.dx - 2.3 * s, at.dy - 4 * s, at.dx + 2.3 * s, at.dy), color, cap: 0.7 * s, capColor: const Color(0xFF8A5A3A));
    if (hot) steam(at + Offset(0, -5 * s), s: s);
  }

  /// Puffs of steam rising and thinning.
  void steam(Offset from, {double s = 1}) {
    for (var i = 0; i < 3; i++) {
      final p = run(10, i / 3 + from.dx * 0.013);
      final at = Offset(from.dx + math.sin((p + i * 0.3) * 2 * math.pi) * 1.4 * s, from.dy - p * 10 * s);
      canvas.drawCircle(at, (0.9 + p * 1.6) * s, Paint()..color = Colors.white.withValues(alpha: math.sin(p * math.pi) * (evening ? 0.4 : 0.7)));
    }
  }

  void stool(Offset at, Color color, {double height = 8}) {
    shadow(at, 4.4);
    for (final dx in const [-2.8, 2.8]) {
      line(Offset(at.dx + dx * 0.7, at.dy - height + 1), Offset(at.dx + dx, at.dy), slate, 0.9);
    }
    cyl(Rect.fromLTRB(at.dx - 3.9, at.dy - height - 1, at.dx + 3.9, at.dy - height + 1.6), color, cap: 1.1);
  }

  /// A chair seen from the side.
  void chair(Offset at, Color color, {bool facingLeft = false, double s = 1}) {
    final d = facingLeft ? -1.0 : 1.0;
    shadow(at, 5 * s);
    line(Offset(at.dx - 3 * s, at.dy - 7 * s), Offset(at.dx - 3.4 * s, at.dy), slate, 0.9 * s);
    line(Offset(at.dx + 3 * s, at.dy - 7 * s), Offset(at.dx + 3.4 * s, at.dy), slate, 0.9 * s);
    soft(Rect.fromLTWH(at.dx - d * 4.2 * s - 1.2 * s, at.dy - 18 * s, 2.4 * s, 11 * s), color);
    soft(Rect.fromCenter(center: at + Offset(0, -7.6 * s), width: 9.4 * s, height: 2.6 * s), lighter(color, 0.08));
  }

  void bench(Offset at, {double width = 26, Color color = wood}) {
    shadow(at, width * 0.56);
    for (final dx in [-width / 2 + 3, width / 2 - 3]) {
      canvas.drawRRect(RRect.fromLTRBR(at.dx + dx - 0.9, at.dy - 17, at.dx + dx + 0.9, at.dy, const Radius.circular(0.6)), Paint()..color = c(slate));
    }
    for (final y in [at.dy - 17.0, at.dy - 13.4]) {
      box(Rect.fromLTRB(at.dx - width / 2, y, at.dx + width / 2, y + 2.4), color, top: 0.5, side: 1.4, r: 0.7);
    }
    box(Rect.fromLTRB(at.dx - width / 2, at.dy - 8, at.dx + width / 2, at.dy - 6), color, top: 2.6, side: 1.6, r: 0.7);
  }

  void sofa(Offset at, Color color, {double width = 40}) {
    shadow(at, width * 0.56);
    final l = at.dx - width / 2;
    soft(Rect.fromLTWH(l + 2, at.dy - 21, width - 4, 15), darker(color, 0.08), r: 5);
    soft(Rect.fromLTWH(l, at.dy - 11.5, width, 10.5), color, r: 4);
    soft(Rect.fromLTWH(l + 9, at.dy - 18, 8, 7.6), mustard, r: 2.6);
    soft(Rect.fromLTWH(l + width - 18, at.dy - 17.4, 8, 7.2), cream, r: 2.6);
    soft(Rect.fromLTWH(l - 1.5, at.dy - 15.5, 7, 14.5), lighter(color, 0.08), r: 3.5);
    soft(Rect.fromLTWH(l + width - 5.5, at.dy - 15.5, 7, 14.5), darker(color, 0.04), r: 3.5);
  }

  /// Shelves of books standing on the floor.
  void bookshelf(Rect f, {int shelves = 3, int seed = 0}) {
    shadow(Offset(f.center.dx + 1, f.bottom), f.width * 0.6);
    box(f, wood, top: 2.6, side: 2.6);
    final inner = f.deflate(1.6);
    canvas.drawRect(inner, Paint()..color = darker(c(wood), 0.34));
    final each = inner.height / shelves;
    for (var i = 0; i < shelves; i++) {
      final floor = inner.top + each * (i + 1);
      var x = inner.left + 0.6;
      var k = 0;
      while (x < inner.right - 2) {
        final thick = 1.6 + rnd(seed + i * 31 + k) * 1.4;
        final tall = each * (0.52 + rnd(seed + i * 17 + k * 3) * 0.34);
        if (rnd(seed + i * 13 + k * 5) > 0.16) {
          canvas.drawRRect(
            RRect.fromLTRBR(x, floor - 0.8 - tall, math.min(x + thick, inner.right - 0.4), floor - 0.8, const Radius.circular(0.4)),
            Paint()..color = c(_books[(seed + i * 3 + k) % _books.length]),
          );
        }
        x += thick + 0.5;
        k++;
      }
      canvas.drawRect(Rect.fromLTRB(inner.left, floor - 0.8, inner.right, floor), Paint()..color = c(wood));
    }
  }

  /// A desk; things on it go at `at.dy - height - 3.6`.
  void desk(Offset at, {double width = 36, double height = 12, Color top = wood}) {
    shadow(at, width * 0.55);
    for (final x in [at.dx - width / 2 + 2.5, at.dx + width / 2 - 2.5]) {
      canvas.drawRRect(RRect.fromLTRBR(x - 0.9, at.dy - height, x + 0.9, at.dy, const Radius.circular(0.6)), Paint()..color = c(slate));
    }
    box(Rect.fromLTRB(at.dx - width / 2, at.dy - height - 2, at.dx + width / 2, at.dy - height), top, top: 3.6, side: 2.4, r: 0.6);
  }

  /// A screen with work going on.
  void monitor(Offset at, {double s = 1}) {
    canvas.drawRRect(RRect.fromLTRBR(at.dx - 1 * s, at.dy - 4 * s, at.dx + 1 * s, at.dy, Radius.circular(0.5 * s)), Paint()..color = c(steel));
    canvas.drawOval(Rect.fromCenter(center: at, width: 7 * s, height: 1.8 * s), Paint()..color = c(slate));
    final f = Rect.fromLTWH(at.dx - 8 * s, at.dy - 15 * s, 16 * s, 11 * s);
    glow(f.center, 13 * s, const Color(0xFF8FD0FF), o: evening ? 0.3 : 0.08);
    canvas.drawRRect(RRect.fromRectAndRadius(f, Radius.circular(1.6 * s)), Paint()..color = c(const Color(0xFF2E2A4A), 0.4));
    final screen = f.deflate(1.1 * s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(screen, Radius.circular(0.9 * s)),
      Paint()..shader = ui.Gradient.linear(screen.topLeft, screen.bottomRight, const [Color(0xFF9FD8FF), Color(0xFFA596F5)]),
    );
    for (final (i, part) in const [0.62, 0.4, 0.78].indexed) {
      final y = screen.top + (2 + i * 2.3) * s;
      final length = (screen.width - 3 * s) * part * (i == 2 ? run(4) : 1);
      canvas.drawLine(Offset(screen.left + 1.5 * s, y), Offset(screen.left + 1.5 * s + length, y), _stroke(Colors.white.withValues(alpha: 0.85), 0.8 * s));
    }
  }

  /// A row of waiting-room seats.
  void seats(Offset at, int n, Color color, {double s = 1}) {
    final width = n * 8.0 * s;
    shadow(at, width * 0.56);
    for (final x in [at.dx - width / 2 + 2 * s, at.dx + width / 2 - 2 * s]) {
      canvas.drawRect(Rect.fromLTRB(x - 0.7 * s, at.dy - 5 * s, x + 0.7 * s, at.dy), Paint()..color = c(slate));
    }
    canvas.drawRRect(
      RRect.fromLTRBR(at.dx - width / 2, at.dy - 5.4 * s, at.dx + width / 2, at.dy - 4.2 * s, Radius.circular(0.5 * s)),
      Paint()..color = c(slate),
    );
    for (var i = 0; i < n; i++) {
      final x = at.dx - width / 2 + i * 8 * s + 0.8 * s;
      soft(Rect.fromLTWH(x, at.dy - 15.5 * s, 6.4 * s, 9.5 * s), color, r: 2 * s);
      soft(Rect.fromLTWH(x - 0.3 * s, at.dy - 7.8 * s, 7 * s, 3.2 * s), lighter(color, 0.12), r: 1.4 * s);
    }
  }

  void suitcase(Offset at, Color color, {double s = 1}) {
    shadow(at, 5 * s);
    canvas.drawRRect(RRect.fromLTRBR(at.dx - 2.2 * s, at.dy - 17.5 * s, at.dx + 2.2 * s, at.dy - 11 * s, Radius.circular(1 * s)), _stroke(c(slate), 0.8 * s));
    soft(Rect.fromLTRB(at.dx - 4.8 * s, at.dy - 12.6 * s, at.dx + 4.8 * s, at.dy - 1 * s), color, r: 1.8 * s);
    canvas.drawRect(Rect.fromLTRB(at.dx - 4.8 * s, at.dy - 8.8 * s, at.dx + 4.8 * s, at.dy - 7.8 * s), Paint()..color = darker(c(color), 0.24));
    for (final dx in [-3.0, 3.0]) {
      canvas.drawCircle(at + Offset(dx * s, -0.7 * s), 0.9 * s, Paint()..color = c(slate));
    }
  }

  // ---- food and trade ----

  /// A stall under a striped awning; goods go on its counter at `at.dy - 12`.
  void stall(Offset at, {double width = 38, double height = 30, Color a = coral, Color b = cream, Color counter = wood}) {
    shadow(at + const Offset(0, 1), width * 0.56);
    for (final x in [at.dx - width / 2 + 2, at.dx + width / 2 - 2]) {
      canvas.drawRRect(RRect.fromLTRBR(x - 0.8, at.dy - height, x + 0.8, at.dy, const Radius.circular(0.8)), Paint()..color = c(darkWood));
    }
    box(Rect.fromLTRB(at.dx - width / 2, at.dy - 11, at.dx + width / 2 - 2, at.dy), counter, top: 3, side: 2.5);
    final top = at.dy - height - 4.5, hem = at.dy - height + 4.5;
    final n = (width / 5.4).round();
    final each = (width + 6) / n;
    for (var i = 0; i < n; i++) {
      final x = at.dx - width / 2 - 3 + i * each;
      final color = c(i.isEven ? a : b);
      canvas.drawArc(Rect.fromLTWH(x, hem - each / 2, each, each), 0, math.pi, true, Paint()..color = darker(color, 0.1));
      canvas.drawPath(
        Path()
          ..moveTo(x + 2.4, top)
          ..lineTo(x + each + 2.4, top)
          ..lineTo(x + each, hem)
          ..lineTo(x, hem)
          ..close(),
        _down(Rect.fromLTWH(x, top, each, hem - top), [lighter(color, 0.16), color]),
      );
    }
  }

  /// A crate with a row of round goods.
  void crate(Offset at, List<Color> goods, {double width = 11}) {
    shadow(at, width * 0.6);
    for (final (i, color) in goods.indexed) {
      final x = at.dx - width / 2 + 2.8 + i * (width - 3.6) / math.max(1, goods.length - 1);
      ball(Offset(x, at.dy - 7.6 - (i.isOdd ? 0.9 : 0)), 2.3, color);
    }
    box(Rect.fromLTRB(at.dx - width / 2, at.dy - 5.6, at.dx + width / 2, at.dy), wood, top: 2.2, side: 2);
  }

  /// A sack heaped with a spice.
  void sack(Offset at, Color spice, {double s = 1}) {
    shadow(at, 5.4 * s);
    final cloth = c(const Color(0xFFE8D2A8));
    final heap = c(spice);
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - 4.4 * s, at.dy - 8 * s)
        ..quadraticBezierTo(at.dx, at.dy - 15.5 * s, at.dx + 4.4 * s, at.dy - 8 * s)
        ..close(),
      _across(Rect.fromLTWH(at.dx - 4.4 * s, at.dy - 15 * s, 8.8 * s, 7 * s), [lighter(heap, 0.32), heap, darker(heap, 0.2)], const [0, 0.5, 1]),
    );
    canvas.drawPath(
      Path()
        ..moveTo(at.dx - 4.4 * s, at.dy)
        ..quadraticBezierTo(at.dx - 6.6 * s, at.dy - 5 * s, at.dx - 4.7 * s, at.dy - 8 * s)
        ..lineTo(at.dx + 4.7 * s, at.dy - 8 * s)
        ..quadraticBezierTo(at.dx + 6.6 * s, at.dy - 5 * s, at.dx + 4.4 * s, at.dy)
        ..close(),
      _across(Rect.fromLTWH(at.dx - 6 * s, at.dy - 8 * s, 12 * s, 8 * s), [lighter(cloth, 0.2), cloth, darker(cloth, 0.24)], const [0, 0.45, 1]),
    );
    soft(Rect.fromCenter(center: at + Offset(0, -8 * s), width: 10.6 * s, height: 2 * s), const Color(0xFFF5E6C6));
  }

  /// A woven hanging: bands, and diamonds down its middle.
  void tapestry(Rect f, Color ground, Color band, Color motif) {
    canvas.drawRect(f.shift(const Offset(0.7, 0.9)), Paint()..color = _shade.withValues(alpha: 0.16));
    final base = c(ground);
    canvas.drawRRect(RRect.fromRectAndRadius(f, const Radius.circular(0.8)), _down(f, [lighter(base, 0.12), darker(base, 0.1)]));
    for (final y in [f.top + 2, f.bottom - 3.6]) {
      canvas.drawRect(Rect.fromLTRB(f.left, y, f.right, y + 1.6), Paint()..color = c(band));
    }
    final n = ((f.height - 12) / 6).floor();
    for (var i = 0; i < n; i++) {
      final at = Offset(f.center.dx, f.top + 8.5 + i * 6);
      final r = math.min(2.6, f.width * 0.22);
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - r)
          ..lineTo(at.dx + r, at.dy)
          ..lineTo(at.dx, at.dy + r)
          ..lineTo(at.dx - r, at.dy)
          ..close(),
        Paint()..color = c(i.isEven ? motif : band),
      );
    }
    for (var x = f.left + 0.8; x < f.right; x += 1.6) {
      canvas.drawLine(Offset(x, f.bottom), Offset(x, f.bottom + 1.6), _stroke(c(band), 0.45));
    }
  }

  /// A coffee machine with a waiting cup.
  void espresso(Offset at) {
    box(Rect.fromLTRB(at.dx - 6.5, at.dy - 11.5, at.dx + 6.5, at.dy), const Color(0xFFE2E4EE), top: 2.5, side: 2.2, r: 1.2);
    canvas.drawRRect(RRect.fromLTRBR(at.dx - 4.8, at.dy - 9.2, at.dx + 4.8, at.dy - 6.6, const Radius.circular(0.8)), Paint()..color = c(slate));
    canvas.drawRect(Rect.fromLTRB(at.dx - 1.2, at.dy - 6.6, at.dx + 1.2, at.dy - 5), Paint()..color = c(steel));
    cup(Offset(at.dx, at.dy - 0.4), s: 0.62);
    canvas.drawCircle(Offset(at.dx + 3.4, at.dy - 7.9), 0.7, Paint()..color = Color.lerp(coral, const Color(0xFFFFE08A), 0.5 + 0.5 * wave(12))!);
  }

  /// Pastries under a glass dome.
  void pastries(Offset at, {double s = 1}) {
    canvas.drawOval(Rect.fromCenter(center: at, width: 12.4 * s, height: 2.8 * s), Paint()..color = c(const Color(0xFFFFFDF7)));
    ball(at + Offset(-2.3 * s, -2 * s), 2 * s, const Color(0xFFE8B25A));
    ball(at + Offset(2.1 * s, -1.9 * s), 1.9 * s, const Color(0xFFD9944A));
    ball(at + Offset(0, -4.2 * s), 1.8 * s, const Color(0xFFF0C673));
    final dome = Path()
      ..moveTo(at.dx - 5.6 * s, at.dy - 0.4 * s)
      ..cubicTo(at.dx - 5.6 * s, at.dy - 10 * s, at.dx + 5.6 * s, at.dy - 10 * s, at.dx + 5.6 * s, at.dy - 0.4 * s)
      ..close();
    canvas.drawPath(dome, Paint()..color = Colors.white.withValues(alpha: 0.26));
    canvas.drawPath(dome, _stroke(Colors.white.withValues(alpha: 0.75), 0.4 * s));
    canvas.drawArc(
      Rect.fromCenter(center: at + Offset(0, -3.6 * s), width: 8 * s, height: 9 * s),
      3.5,
      0.9,
      false,
      _stroke(Colors.white.withValues(alpha: 0.9), 0.7 * s),
    );
    canvas.drawCircle(at + Offset(0, -7.9 * s), 0.8 * s, Paint()..color = c(steel));
  }

  // ---- travel ----

  /// A train car seen from the side, its nose to the left ([flip] turns it round).
  void train(Offset at, {double length = 64, Color color = const Color(0xFFFFFDF7), Color stripe = purple, bool flip = false}) {
    canvas.save();
    if (flip) {
      canvas.translate(at.dx * 2, 0);
      canvas.scale(-1, 1);
    }
    shadow(at + const Offset(0, 0.6), length * 0.52, ry: 2.6, o: 0.32);
    final f = Rect.fromLTRB(at.dx - length / 2, at.dy - 22, at.dx + length / 2, at.dy - 2.6);
    final base = c(color);
    final body = RRect.fromRectAndCorners(
      f,
      topLeft: const Radius.circular(13),
      bottomLeft: const Radius.circular(5),
      topRight: const Radius.circular(4),
      bottomRight: const Radius.circular(2),
    );
    canvas.drawRRect(body, _down(f, [lighter(base, 0.1), base, darker(base, 0.2)], const [0, 0.6, 1]));
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(Rect.fromLTRB(f.left, f.bottom - 6.6, f.right, f.bottom - 4), Paint()..color = c(stripe));
    final glass = evening ? const Color(0xFFFFE9B0) : c(const Color(0xFF9FD4FF));
    // The windscreen, then the windows down its side.
    canvas.drawPath(
      Path()
        ..moveTo(f.left + 2.4, f.top + 12)
        ..quadraticBezierTo(f.left + 4, f.top + 4.6, f.left + 11, f.top + 4.2)
        ..lineTo(f.left + 11, f.top + 12)
        ..close(),
      Paint()..color = glass,
    );
    for (var x = f.left + 15; x < f.right - 6; x += 9.6) {
      canvas.drawRRect(RRect.fromLTRBR(x, f.top + 4.6, x + 6.8, f.top + 12, const Radius.circular(1.6)), Paint()..color = glass);
    }
    canvas.restore();
    for (var x = f.left + 9; x < f.right - 3; x += 12) {
      canvas.drawCircle(Offset(x, at.dy - 1.9), 1.9, Paint()..color = c(const Color(0xFF3F3A5C)));
    }
    glow(Offset(f.left + 1.5, f.bottom - 9), 9, lampLight, o: 0.7 * lamp);
    canvas.drawCircle(Offset(f.left + 2.2, f.bottom - 9), 1, Paint()..color = const Color(0xFFFFF3C4));
    canvas.restore();
  }

  /// An aeroplane in the sky, climbing.
  void plane(Offset at, double s, {double tilt = -0.2}) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(tilt);
    canvas.scale(s);
    final body = c(Colors.white, 0.5);
    final wing = c(const Color(0xFFCBD3E6), 0.4);
    canvas.drawPath(
      Path()
        ..moveTo(-1, -1)
        ..lineTo(-5.5, -7)
        ..lineTo(-2.4, -7)
        ..lineTo(3.4, -1)
        ..close(),
      Paint()..color = darker(wing, 0.12),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-11, -1.6)
        ..lineTo(-13.4, -6.4)
        ..lineTo(-10.6, -6.4)
        ..lineTo(-7, -1.6)
        ..close(),
      Paint()..color = c(purple, 0.4),
    );
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        -12,
        -2.3,
        12,
        2.3,
        topLeft: const Radius.circular(1.6),
        bottomLeft: const Radius.circular(2.6),
        topRight: const Radius.circular(2.6),
        bottomRight: const Radius.circular(2.6),
      ),
      Paint()..shader = ui.Gradient.linear(const Offset(0, -2.3), const Offset(0, 2.3), [lighter(body, 0.3), body, darker(body, 0.18)], const [0, 0.5, 1]),
    );
    for (var x = -6.0; x < 8; x += 2.4) {
      canvas.drawCircle(Offset(x, -0.5), 0.5, Paint()..color = c(const Color(0xFF6CB6FF), 0.5));
    }
    canvas.drawPath(
      Path()
        ..moveTo(-0.6, 0.6)
        ..lineTo(-6.4, 7.6)
        ..lineTo(-3, 7.6)
        ..lineTo(4.6, 0.6)
        ..close(),
      Paint()..color = wing,
    );
    canvas.restore();
  }

  /// A cat asleep, its tail not quite.
  void cat(Offset at, {Color color = const Color(0xFFF2A65A)}) {
    shadow(at + const Offset(0, 0.3), 6.4, ry: 1.4);
    final fur = c(color);
    final swish = wave(8, 0.2);
    canvas.drawPath(
      Path()
        ..moveTo(at.dx + 4.6, at.dy - 1.6)
        ..quadraticBezierTo(at.dx + 9.5, at.dy - 1 - swish * 0.8, at.dx + 8.6 + swish * 0.6, at.dy - 5.4 - swish * 0.5),
      _stroke(darker(fur, 0.12), 1.7),
    );
    canvas.drawOval(
      Rect.fromLTRB(at.dx - 5.4, at.dy - 6 - 0.25 * wave(6), at.dx + 6, at.dy),
      Paint()..shader = ui.Gradient.radial(at + const Offset(-1, -5), 8, [lighter(fur, 0.3), fur, darker(fur, 0.2)], const [0, 0.5, 1]),
    );
    final head = at + const Offset(-4.8, -3.6);
    for (final dx in const [-2.0, 1.2]) {
      canvas.drawPath(
        Path()
          ..moveTo(head.dx + dx - 1.2, head.dy - 1.6)
          ..lineTo(head.dx + dx, head.dy - 4.6)
          ..lineTo(head.dx + dx + 1.4, head.dy - 1.8)
          ..close(),
        Paint()..color = darker(fur, 0.1),
      );
    }
    ball(head, 3.1, color);
    for (final dx in const [-1.3, 1.1]) {
      canvas.drawArc(Rect.fromCenter(center: head + Offset(dx, 0.2), width: 1.3, height: 1), 0.2, 2.7, false, _stroke(const Color(0xFF3A2A3C), 0.35));
    }
  }

  // ---- for a scene's own shapes ----

  /// Fills [path] with a colour that deepens downward.
  void fill(Path path, Rect bounds, Color top, Color bottom) => canvas.drawPath(path, _down(bounds, [c(top), c(bottom)]));

  void stroke(Path path, Color color, double width) => canvas.drawPath(path, _stroke(c(color), width));

  void rect(Rect f, Color color, {double r = 0}) => canvas.drawRRect(RRect.fromRectAndRadius(f, Radius.circular(r)), Paint()..color = c(color));

  void oval(Rect f, Color color) => canvas.drawOval(f, Paint()..color = c(color));

  /// A rug lying on the floor.
  void rug(Offset at, double rx, double ry, Color ground, Color ring) {
    oval(Rect.fromCenter(center: at, width: rx * 2, height: ry * 2), ground);
    canvas.drawOval(Rect.fromCenter(center: at, width: rx * 1.66, height: ry * 1.56), _stroke(c(ring), 0.8));
    canvas.drawOval(Rect.fromCenter(center: at, width: rx * 0.9, height: ry * 0.8), Paint()..color = c(ring).withValues(alpha: 0.5));
  }

  /// A house front with rows of windows, lit here and there in the evening.
  void building(Rect f, Color color, {int seed = 0, int cols = 3, Color? door, bool awning = false}) {
    box(f, color, top: 2.6, side: 2.8, r: 1.4);
    final trim = lighter(c(color), 0.36);
    canvas.drawRect(Rect.fromLTRB(f.left, f.top + 2, f.right, f.top + 3), Paint()..color = trim);
    final ground = door == null ? 0.0 : 11.0;
    final rows = math.max(1, ((f.height - 6 - ground) / 9.5).floor());
    final each = f.width / (cols * 2 + 1);
    for (var row = 0; row < rows; row++) {
      for (var k = 0; k < cols; k++) {
        final pane = Rect.fromLTWH(f.left + each * (1 + k * 2), f.top + 5.5 + row * 9.5, each, 5.6);
        final lit = evening && rnd(seed + row * 7 + k * 3 + 1) > 0.4;
        canvas.drawRRect(RRect.fromRectAndRadius(pane, const Radius.circular(1)), Paint()..color = lit ? const Color(0xFFFFDE96) : c(const Color(0xFF9CCBF2)));
        canvas.drawRect(Rect.fromLTRB(pane.left - 0.5, pane.bottom, pane.right + 0.5, pane.bottom + 0.8), Paint()..color = trim);
      }
    }
    if (door != null) {
      final d = Rect.fromLTRB(f.center.dx - 3.4, f.bottom - 9.5, f.center.dx + 3.4, f.bottom);
      canvas.drawRRect(RRect.fromRectAndCorners(d, topLeft: const Radius.circular(3.4), topRight: const Radius.circular(3.4)), Paint()..color = c(door));
      canvas.drawCircle(Offset(d.right - 1.5, d.center.dy + 1), 0.5, Paint()..color = c(mustard));
      if (awning) {
        final shade = c(door);
        canvas.drawPath(
          Path()
            ..moveTo(f.left + 3.4, d.top - 5)
            ..lineTo(f.right - 3.4, d.top - 5)
            ..lineTo(f.right - 1.4, d.top - 1.2)
            ..lineTo(f.left + 1.4, d.top - 1.2)
            ..close(),
          _down(Rect.fromLTWH(f.left, d.top - 5, f.width, 4), [lighter(shade, 0.25), shade]),
        );
      }
    }
  }
}
