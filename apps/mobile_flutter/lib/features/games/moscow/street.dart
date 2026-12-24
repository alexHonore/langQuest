import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'characters.dart';
import 'furnishings.dart';
import 'neighborhood.dart';
import 'preferences.dart';
import 'projection.dart';

part 'home_painter.dart';

class MoscowStreet extends CustomPainter {
  MoscowStreet(this.world, this.settings, this.buffer) : super(repaint: world);
  final Neighborhood world;
  final CitySettings settings;
  final FaceBuffer buffer;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (world.flat case final room?) {
      _Frame(canvas, StreetCamera.roomView(size, world), buffer, settings, world).paintHome(room);
      return;
    }
    _Frame(canvas, StreetCamera(size, world), buffer, settings, world).paint();
  }

  @override
  bool shouldRepaint(MoscowStreet oldDelegate) => true;
}

class _Frame extends Projection {
  _Frame(super.canvas, super.camera, super.batch, this.settings, this.world);
  final CitySettings settings;
  final Neighborhood world;
  late final Size size = camera.size;
  late final cast = Cast(canvas, settings.look);
  final brush = Paint();
  final objects = <({double z, VoidCallback draw})>[];
  static const green = 0x205146, gold = 0xffad21, ivory = 0xffecc5;
  void rect(double x, double y, double w, double h, int rgb) {
    canvas.drawRect(Rect.fromLTWH(x, y, w, h), brush..color = Color(rgb | 0xff000000));
  }

  void blob(Offset p, double w, double h, int rgb) {
    canvas.drawOval(Rect.fromCenter(center: p, width: w, height: h), brush..color = Color(rgb | 0xff000000));
  }

  // The café is taller than the street props. Cull a prop when the ray
  // to its base passes through one of the currently visible walls. This
  // keeps the trees in the back courtyard from covering the café sign.
  bool _behindCafe(Offset p) {
    if (world.zone != 1 || world.inside) return false;
    final z = camera.target.dy < cafe.top ? cafe.top : cafe.bottom;
    if ((camera.target.dy < cafe.top || camera.target.dy > cafe.bottom) && (camera.target.dy - z) * (p.dy - z) < 0 && (eyeZ - z) * (p.dy - z) < 0) {
      final x = eyeX + (p.dx - eyeX) * (z - eyeZ) / (p.dy - eyeZ);
      if (x > cafe.left && x < cafe.right) return true;
    }
    if (camera.target.dx > cafe.right && eyeX > cafe.right && p.dx < cafe.right) {
      final y = eyeZ + (p.dy - eyeZ) * (cafe.right - eyeX) / (p.dx - eyeX);
      if (y > cafe.top && y < cafe.bottom) return true;
    }
    return false;
  }

  void item(Offset p, double radius, VoidCallback draw, {double shift = 0, bool obstructs = false}) {
    if (!camera.visible(p, radius) || _behindCafe(p)) return;
    final z = camera.depth(p);
    if (z < .32 || obstructs && z < camera.distance - .24 && camera.side(p).abs() < radius * .67 && !(p == stall.center && world.focus == Neighbor.valentina)) {
      return;
    }
    objects.add((z: z + shift, draw: draw));
  }

  void paint() {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _sky();
    _ground();
    _facades();
    for (final shop in world.shopsHere) {
      final p = shop.pos, side = shop.side;
      final dir = side ? Offset(0, -p.dx.sign) : const Offset(1, 0);
      final center = p + Offset(dir.dy, -dir.dx) * .43;
      item(p, 1.6, () {
        if (shop == StreetShop.home || shop == StreetShop.furniture) {
          entrance(shop, dir, center);
          return;
        }
        box(
          Rect.fromCenter(center: p, width: side ? .78 : 2.12, height: side ? 2.12 : .78),
          0,
          1.04,
          0x187565,
          lid: ivory,
        );
        box(
          Rect.fromCenter(center: p, width: side ? 1.04 : 2.32, height: side ? 2.32 : 1.04),
          2.15,
          2.32,
          0x934158,
          lid: gold,
        );
        for (final d in [-1.0, 1.0]) {
          _post(p + dir * d, .06, 1, 2.32, 0x763821);
        }
        flush();
        sign(canvas, camera, center - dir * 1.12, center + dir * 1.12, 2.75, .58, world.sign(shop.sign), 0x251d50);
      }, obstructs: true);
    }
    flush();
    if (world.zone == 1 && !world.inside) {
      for (final p in trees) {
        item(p, 1.85, () => _tree(p), obstructs: true);
      }
      for (final p in benches) {
        item(p, 1.15, () => _bench(p));
      }
      for (final p in lamps) {
        item(p, .35, () => _lamp(p), obstructs: true);
      }
      for (final p in tables) {
        item(p, 1, () => _terrace(p));
      }
      for (int j = 0; j < 8; j++) {
        final p = Offset(pond.left, pond.top + j * 1.125);
        _rail(p, p + const Offset(0, 1.125));
        _rail(p + const Offset(4.6, 0), p + const Offset(4.6, 1.125));
      }
      for (int j = 0; j < 4; j++) {
        for (final z in [pond.top, pond.bottom]) {
          final p = Offset(pond.left + j * 1.15, z);
          _rail(p, p + const Offset(1.15, 0));
        }
      }
      item(metro.center, 2.3, _metro, obstructs: true);
      item(stall.center, 1.65, _market, obstructs: true);
    } else {
      final z = world.zone;
      final y = world.inside ? 2.13 : world.north + 1.8;
      final tint = const [0xab3946, green, 0xac7133, 0x9a395f, 0x214571, 0x157072, 0x9c3146, 0x4c7fb4, 0x1d5974][z];
      final p = Offset(0, y);
      item(p, 6, () {
        box(
          Rect.fromCenter(center: p, width: world.inside ? 10 : 7, height: .34),
          0,
          4.42,
          tint,
          lid: ivory,
        );
        for (final d in [-1.0, 1.0]) {
          for (int j = 0; j < 4; j++) {
            final at = Offset(d * 2.43, y - .34);
            box(Rect.fromCenter(center: at, width: 1.42, height: .33), .65 * j + .33, .65 * j + .83, 0x4c5f82, lid: gold);
          }
        }
        flush();
        sign(
          canvas,
          camera,
          Offset(-2.78, y - .23),
          Offset(2.78, y - .23),
          3.9,
          .61,
          world.sign(const ['ИСКРА', 'КАФЕ', 'КНИГИ', 'АТЕЛЬЕ', 'ПЛАНЕТАРИЙ', 'ВОКЗАЛ', 'МАСТЕРСКАЯ', 'СПОРТ', 'ТЕПЛОХОД'][z]),
          ivory,
        );
      });
      if (world.inside) {
        item(const Offset(0, -.73), 3, () => box(const Rect.fromLTRB(-3, -.89, 3, -.54), 0, .92, 0x984b2c, lid: ivory));
      } else {
        for (final d in [-1.0, 1.0]) {
          final p = Offset(d * 5.44, 3.9);
          item(p, 1.5, () => _tree(p), obstructs: true);
          final lamp = Offset(d * 4.61, -3.41);
          item(lamp, .35, () => _lamp(lamp), obstructs: true);
        }
      }
    }
    if (world.treasure case final t?) {
      item(t, .57, () {
        _shadow(t, .45);
        flush();
        final k = camera.focal / camera.depth(t);
        blob(camera.point(t, .49), k * .59, k * .59, gold);
        blob(camera.point(t, .49), k * .38, k * .38, world.object == 'ballon rouge' ? 0xe42d51 : 0x5c41cc);
      });
    }
    final nearest = world.focus == null ? world.nearest : null;
    for (final e in world.people.entries) {
      if (e.key == Neighbor.valentina && world.zone == 1 && !world.inside) continue;
      item(e.value.pos, 1.12, () => _human(e.key, e.value));
    }
    item(world.player.pos, .52, () => _human(null, world.player));
    objects.sort((a, b) => b.z.compareTo(a.z));
    for (final o in objects) {
      o.draw();
    }
    flush();
    if (nearest != null) {
      final p = world.people[nearest]!.pos;
      final point = camera.point(p, 2.24);
      if (camera.depth(p) > 2.65 && point.dx >= 20 && point.dx <= size.width - 20) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: point, width: 37, height: 28), const Radius.circular(14)),
          brush..color = Colors.white,
        );
        canvas.drawPath(
          Path()
            ..moveTo(point.dx - 5, point.dy + 13)
            ..lineTo(point.dx, point.dy + 19)
            ..lineTo(point.dx + 5, point.dy + 13)
            ..close(),
          brush,
        );
        for (int i = -1; i <= 1; i++) {
          blob(point + Offset(8.0 * i, 0), 4.5, 4.5, 0x6654e8);
        }
      }
    }
    canvas.restore();
  }

  void _sky() {
    final sky = Rect.fromLTWH(0, 0, size.width, camera.horizon + 3);
    canvas.drawRect(
      sky,
      brush
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff4d9bf9), Color(0xffb8e5ff), Color(0xffffe0b2)],
        ).createShader(sky),
    );
    brush.shader = null;
    rect(0, camera.horizon, size.width, size.height, 0xefd2b4);
    final step = camera.focal * .68;
    for (int i = -3; i < 4; i++) {
      final x = size.width / 2 - angleDelta(camera.heading, 0) * camera.focal + i * step;
      final y = size.height * (.105 + .04 * (i.abs() % 3));
      blob(Offset(x, y), 98, 20, 0xfff5ec);
      blob(Offset(x - 17, y - 8), 43, 26, 0xfff9f0);
      blob(Offset(x + 10, y - 12), 51, 36, 0xfff9f0);
    }
    final angle = angleDelta(.065, camera.heading);
    if (angle.abs() > 1.3) return;
    canvas.save();
    canvas.translate(size.width / 2 + math.tan(angle) * camera.focal, camera.horizon);
    canvas.scale(camera.focal / 495);
    // A stepped Stalin-era high-rise above the old apartment roofs.
    for (int j = -3; j <= 3; j++) {
      final h = [174.0, 130.0, 100.0, 85.0][j.abs()];
      final x = j * 22.0;
      rect(x - 12, -h, 24, h, 0xffeee0);
      rect(x + 5, -h, 7, h, 0xb7bed8);
      rect(x - 8, -h - 7, 16, 7, 0xe4dce0);
      rect(x - 1, -h - 21, 2, 15, 0xffefd1);
      for (int l = 0; l < 3; l++) {
        rect(x - 9 + l * 5, -h + 6, 2, h - 10, 0xb9c7dd);
      }
    }
    rect(-2, -211, 4, 33, 0x94b0cf);
    rect(-.9, -235, 1.8, 28, 0xd3a257);
    blob(const Offset(0, -235), 6, 6, gold);
    canvas.restore();
  }

  void _ground() {
    final step = settings.saver ? 1.12 : .66;
    for (double z = -9; z < 25; z += step) {
      for (double x = -11; x < 14; x += step * 1.75) {
        final p = Offset(x, z);
        if (!camera.visible(p, 2 * step) || camera.depth(p) < .75 - step) continue;
        final k = ((x * 43 + z * 373).round().abs() + z.floor()) % 5;
        plane(const [0xf1c49d, 0xeab894, 0xf4c6a0, 0xf2c09a, 0xf6cca6][k], Rect.fromLTWH(x, z, step * 1.75, step), 0);
      }
    }
    if (world.zone != 1 || world.inside) {
      if (world.zone == 8 && !world.inside) plane(0x60b6d0, const Rect.fromLTRB(-7, 5.4, 7, 17), .016);
      flush();
      return;
    }
    plane(0xdeaa93, cafe.inflate(1.3), 0);
    plane(0xdba28a, stall.inflate(.55), 0);
    plane(0xffd4ac, pond.inflate(.32), 0);
    plane(0x60b6d0, pond, 0);
    for (int i = 0; i < 31; i++) {
      final p = Offset(3.75 + ((i * 37) % 19) * .184, 8.25 + ((i * 19) % 32) * .26);
      plane(0x97dbe2, Rect.fromLTWH(p.dx, p.dy, .34 + .17 * (i % 4), .055), .01);
    }
    if (!settings.saver) {
      for (int i = 0; i < 245; i++) {
        final p = Offset(-7.8 + (i * i * 31 % 251) * .073, -5.4 + (i * 77 % 239) * .108);
        if (!camera.visible(p, .2) || camera.depth(p) < 1.1 || pond.contains(p)) continue;
        final d = Offset(i.isEven ? 0.128 : -.095, .067);
        final v = Offset(-d.dy, d.dx) * .52;
        final k = [0xde512b, 0xe88429, 0xffae15][i % 3];
        batch.quad(canvas, k, camera.point(p, 0), camera.point(p + d * .55 + v, 0), camera.point(p + d, 0), camera.point(p + d * .55 - v, 0));
        batch.triangle(canvas, k, camera.point(p + d * .25, 0), camera.point(p + d + v, 0), camera.point(p + d - v, 0));
      }
    }
    flush();
  }

  void _facades() {
    // The perimeter walls sit outside the playable area. Each bay repeats a
    // small set of faces. Skip bays outside the frustum before making windows.
    for (final (origin, dir, count) in const [
      (Offset(-8, 23), Offset(1, 0), 20),
      (Offset(-8, -6), Offset(0, 1), 29),
      (Offset(11, -6), Offset(0, 1), 29),
      (Offset(-8, -6), Offset(1, 0), 19),
    ]) {
      for (int j = 0; j < count; j += 2) {
        final a = origin + dir * j.toDouble(), b = a + dir * 2;
        if (!camera.visible(a + dir, 1.3)) continue;
        final idx = (j ~/ 6 + origin.dy.abs().toInt()) % 5;
        final h = 6.0 + 1.65 * (idx % 3);
        face([0xd4866c, 0xe8af6d, 0xf1bd93, 0x9fb9ab, 0xd78269][idx], a, h, b, 0);
        face(0xba8274, a, .6, b, 0);
        face(ivory, a, h, b, h - .24);
        face(0x56696a, a, h + .35, b, h);
        for (double y = 1.1; y < h - 1.4; y += 2.2) {
          face(ivory, a + dir * .38, y + 1.42, a + dir * 1.62, y);
          face(0x647483, a + dir * .48, y + 1.32, a + dir * 1.52, y + .11);
          if (!settings.saver) {
            face(0xffdfa8, a + dir * .96, y + 1.35, a + dir * 1.04, y + .1);
            face(0xffdfa8, a + dir * .48, y + 1, a + dir * 1.52, y + .93);
            face(0xffedcc, a + dir * .29, y + .08, a + dir * 1.71, y - .04);
          }
        }
      }
    }
    if (world.zone == 1 && !world.inside && camera.visible(cafe.center, 5.6)) {
      // Only the outward-facing walls of the cafe should be seen. When
      // standing against a wall with the camera inside, cut it away.
      if (camera.target.dy < cafe.top) _shopSide(cafe.topLeft, const Offset(1, 0), 6, true);
      if (camera.target.dy > cafe.bottom) _shopSide(cafe.bottomRight, const Offset(-1, 0), 6, false);
      if (camera.target.dx > cafe.right) _shopSide(cafe.topRight, const Offset(0, 1), 8, false);
    }
  }

  void _shopSide(Offset a, Offset axis, int length, bool front) {
    Offset p(double x) => a + axis * x;
    void panel(double x, double y, double w, double h, int color) => face(color, p(x), y + h, p(x + w), y);
    panel(0, 0, length.toDouble(), 9.4, 0xffbc57);
    panel(0, 0, length.toDouble(), 3.9, green);
    panel(0, .28, length.toDouble(), 2.48, 0x884729);
    for (double x = 0; x < length; x += 1) {
      panel(x, .4, .89, 2.19, 0xb8753d);
      panel(x + .09, .53, .7, 1.9, 0xf0a54e);
      panel(x + .27, 1.64, .37, .31, 0xffea99);
      panel(x + .91, 0, .09, 2.8, green);
      if (x % 2 == 0) {
        for (final y in [4.42, 6.97]) {
          panel(x + .31, y, 1.38, 1.93, ivory);
          panel(x + .44, y + .135, 1.12, 1.68, 0x724738);
          panel(x + .51, y + .18, .99, 1.52, 0x56707f);
          panel(x + .965, y + .18, .075, 1.52, ivory);
          panel(x + .47, y + 1.36, 1.02, .07, ivory);
          panel(x + .19, y - .12, 1.6, .17, 0xfff2d2);
          if (y < 6) {
            panel(x + .53, y, .94, .23, 0x657537);
            for (int i = 0; i < 3; i++) {
              panel(x + .59 + i * .28, y + .19, .18, .16, 0xe84930);
            }
          }
        }
      }
    }
    panel(0, 3.85, length.toDouble(), .23, ivory);
    panel(0, 9.1, length.toDouble(), .32, ivory);
    panel(0, 9.42, length.toDouble(), .49, green);
    if (!front) return;
    panel(0, 3.01, length.toDouble(), .09, 0xd99d50);
    flush();
    sign(canvas, camera, p(4.18), p(5.87), 3.80, .67, world.sign('КАФЕ'), 0xffcf70);
    for (int j = 0; j < 14; j++) {
      final left = p(j * 6 / 14), right = p((j + 1) * 6 / 14);
      const out = Offset(0, -1);
      final color = j.isEven ? 0x28724f : ivory;
      if (camera.depth(left + out) > .18 && camera.depth(right + out) > .18) {
        batch.quad(canvas, color, camera.point(left, 3.02), camera.point(right, 3.02), camera.point(right + out, 2.61), camera.point(left + out, 2.61));
        face(color, left + out, 2.61, right + out, 2.37);
      }
    }
  }

  void _shadow(Offset p, double radius) {
    if (camera.depth(p) < 1.2) return;
    flush();
    final k = camera.focal / camera.depth(p);
    final foot = camera.point(p, 0);
    canvas.drawOval(Rect.fromCenter(center: foot, width: radius * k * 1.7, height: radius * k * .62), brush..color = const Color(0x36453552));
    canvas.drawLine(
      foot,
      camera.point(p + Offset(-radius * .95, radius * .55), 0),
      brush
        ..color = const Color(0x26453552)
        ..strokeWidth = radius * k * .65
        ..strokeCap = StrokeCap.round,
    );
  }

  void _tree(Offset p) {
    _shadow(p, .85);
    box(Rect.fromCircle(center: p, radius: .15), 0, 3.82, 0xffecd6, side: 0xc9ae9a);
    for (int i = 0; i < 7; i++) {
      final a = p + Offset(i.isEven ? -.09 : .09, 0);
      box(Rect.fromCenter(center: a, width: .132, height: .303), .28 + i * .46, .35 + i * .46, 0x644337);
    }
    if (camera.depth(p) < .8) return;
    final k = camera.focal / camera.depth(p);
    final autumn = p.dx < 0;
    final palette = autumn ? [0xbd4928, 0xd95921, 0xed7621, 0xf88921, 0xffb623, 0xffcf30] : [0xd66c0e, 0xf68d10, 0xfa9e05, 0xffb310, 0xffc916, 0xffdb33];
    for (final (x, y, r) in const [(-.74, 3.8, 1.02), (.85, 3.95, 1.22), (0.0, 4.95, 1.45), (-.1, 3.9, 1.27)]) {
      final m = camera.point(p, y) + Offset(x * k, 0);
      final center = m - Offset(k * r * .25, k * r * .26);
      Offset rim(int j) => m + Offset(math.cos(j * math.pi / 4 + .24) * r * k, math.sin(j * math.pi / 4 + .24) * r * k * .89);
      for (int j = 0; j < 8; j++) {
        batch.triangle(canvas, palette[[2, 0, 1, 3, 5, 4, 5, 3][j]], rim(j), rim(j + 1), center);
      }
    }
  }

  void _post(Offset p, double r, double low, double high, int color) => box(Rect.fromCircle(center: p, radius: r), low, high, color);
  void _lamp(Offset p) {
    _post(p, .168, 0, .18, green);
    _post(p, .095, .18, .74, green);
    _post(p, .049, .73, 3.51, green);
    _post(p, .194, 3.39, 3.49, green);
    _post(p, .151, 3.49, 4.04, 0xffe6a9);
    _post(p, .238, 4.04, 4.142, green);
    _post(p, .134, 4.14, 4.27, green);
    _post(p, .043, 4.27, 4.38, gold);
  }

  void _bench(Offset p) {
    final dir = p.dx > 0 ? 1 : -1;
    for (final side in [-1, 1]) {
      _post(p + Offset(.03, side * .76), .063, 0, .53, green);
      _post(p + Offset(dir * .23, side * .76), .055, 0, .976, green);
    }
    for (int i = 0; i < 3; i++) {
      box(Rect.fromCenter(center: p + Offset((i - 1) * .17, 0), width: .16, height: 1.81), .42, .49, 0xb8612d, lid: 0xf29e49);
      box(Rect.fromCenter(center: p + Offset(dir * .255, 0), width: .05, height: 1.81), .57 + i * .155, .698 + i * .155, 0xe88133);
    }
  }

  void _rail(Offset p, Offset q) {
    final mid = (p + q) * .5;
    item(mid, .76, () {
      _post(p, .087, 0, .83, 0xe7bc93);
      _post(p, .114, .83, .924, ivory);
      face(green, p, .79, q, .71);
      face(green, p, .2, q, .148);
      if (camera.depth(mid) > 1.1) {
        for (final (a, b) in [(p, q), (q, p)]) {
          batch.quad(canvas, green, camera.point(a, .17), camera.point(b, .72), camera.point(b, .78), camera.point(a, .23));
        }
      }
    });
  }

  void _terrace(Offset p) {
    _shadow(p, .69);
    for (int i in [-1, 1]) {
      final chair = p + Offset(.65 * i, 0);
      _post(chair, .044, 0, .48, green);
      _post(chair, .2, .43, .5, 0xf7ac36);
      box(Rect.fromCenter(center: chair + Offset(.18 * i, 0), width: .06, height: .4), .48, .96, 0xe5a043, lid: ivory);
    }
    _post(p, .072, 0, .745, green);
    _post(p, .384, .71, .8, 0xdb8733);
    _post(p, .089, .8, .946, ivory);
  }

  void _market() {
    final p = stall.center;
    if (camera.depth(p) < 1.3) return;
    _post(stall.topLeft, .063, 0, 2.428, 0x8f3928);
    _post(stall.topRight, .063, 0, 2.428, 0x8f3928);
    if (world.zone == 1 && world.people.containsKey(Neighbor.valentina) && camera.cos > 0) _human(Neighbor.valentina, world.people[Neighbor.valentina]!);
    box(stall, 0, .824, 0xc3412a, lid: 0x8e4124);
    for (int j = 0; j < 6; j++) {
      final a = stall.topLeft + Offset(j * .45, 0), b = a + const Offset(.45, 0);
      final color = j.isEven ? 0xe84228 : ivory;
      if (camera.cos > 0) face(j.isEven ? 0xd45635 : 0xffd5a3, a, .742, b, .119);
      for (int i = 0; i < 2; i++) {
        final l = a + Offset(.126 + i * .21, .192);
        if (camera.depth(l) > .5) {
          flush();
          final point = camera.point(l, .93), k = camera.focal / camera.depth(l);
          cast.oval(point.dx, point.dy, .115 * k, .115 * k, j < 3 ? const Color(0xffec351c) : const Color(0xffffb309));
          blob(point - Offset(.003 * k, .108 * k), .066 * k, .036 * k, 0x4c722a);
        }
      }
      final r = a + const Offset(0, .86), s = b + const Offset(0, .86);
      if (camera.depth(a) > .1 && camera.depth(b) > .1) {
        batch.quad(canvas, color, camera.point(a, 2.41), camera.point(b, 2.41), camera.point(s, 2.92), camera.point(r, 2.92));
        face(color, a, 2.41, b, 2.105);
        const out = Offset(0, 1.75);
        batch.quad(canvas, color, camera.point(a + out, 2.41), camera.point(b + out, 2.41), camera.point(s, 2.92), camera.point(r, 2.92));
      }
    }
    if (world.zone == 1 && world.people.containsKey(Neighbor.valentina) && camera.cos <= 0) _human(Neighbor.valentina, world.people[Neighbor.valentina]!);
  }

  void _metro() {
    box(metro, 0, .42, 0xddbca5, lid: 0x414249);
    for (final x in [metro.left, metro.right]) {
      box(Rect.fromLTWH(x - .144, 19, .29, 3), 0, 1.03, 0xe6c6af, lid: ivory);
      _post(Offset(x, 19.54), .098, 1, 2.98, green);
    }
    box(const Rect.fromLTWH(-2.1, 19.46, 3.8, .18), 2.86, 3.02, green);
    flush();
    const a = Offset(-1.14, 19.42), b = Offset(.74, 19.42);
    sign(canvas, camera, camera.cos > 0 ? a : b, camera.cos > 0 ? b : a, 4.57, 1.93, world.sign('М'), 0xe53326);
  }

  void _human(Neighbor? who, Walker w) {
    final p = w.pos, z = camera.depth(p);
    if (z < 1.1 || who != null && who != world.focus && z < camera.distance - 1.5 && camera.side(p).abs() < .86) return;
    if (who != Neighbor.valentina) _shadow(p, .43);
    flush();
    final k = camera.focal / z;
    final feet = camera.point(p, 0);
    final yaw = world.poseYaw(w);
    final angle = yaw - camera.heading;
    final t = world.reduced ? 0.0 : world.time;
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.scale(k);
    cast.human(who, angle: angle, stride: w.stride, time: t, talking: who == world.focus && world.talking && !world.reduced, tilt: 1.46 / z);
    canvas.restore();
    if (who == Neighbor.olga) {
      final dog = p + Offset(-.65 * math.cos(yaw) + .23 * math.sin(yaw), .65 * math.sin(yaw) + .23 * math.cos(yaw));
      final point = camera.point(dog, 0);
      _shadow(dog, .22);
      canvas.drawLine(
        feet + Offset(-.32 * k * math.cos(angle), -.63 * k),
        point - Offset(0, .32 * k),
        brush
          ..color = const Color(0xff644433)
          ..strokeWidth = .014 * k,
      );
      canvas.save();
      canvas.translate(point.dx, point.dy);
      canvas.scale(camera.focal / camera.depth(dog));
      cast.dog(angle, w.stride);
      canvas.restore();
    }
  }
}
