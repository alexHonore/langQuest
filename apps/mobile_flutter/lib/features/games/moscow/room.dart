part of 'apartment.dart';

/// Orthographic cutaway. The street ticker is paused while the catalogue is
/// open. A drag changes the azimuth, with no second GPU surface or render loop.
class _Room extends CustomPainter {
  _Room(this.ids, this.look, this.a, this.plan, this.light);
  final List<int> ids;
  final Look look;
  final double a;
  final int plan, light;
  late final c = math.cos(a), s = math.sin(a);
  static const wood = Color(0xff865033), cream = Color(0xfffff2d6), oak = Color(0xffb96e41), navy = Color(0xff343253), gold = Color(0xfff9b630);
  late Canvas canvas;
  final paintbrush = Paint();
  Color hue(Fixture f) => f.options[ids[f.index]].color;
  int id(Fixture f) => ids[f.index];
  Offset p(double x, double z, double y) => Offset(x * c - z * s, (x * s + z * c) * .48 - y * .877);
  void face(List<Offset> points, Color color) => canvas.drawPath(Path()..addPolygon(points, true), paintbrush..color = color);
  void block(double x, double z, double y, double w, double d, double h, Color color) {
    final a = p(x, z, y + h), b = p(x + w, z, y + h), c = p(x + w, z + d, y + h), e = p(x, z + d, y + h);
    final drop = Offset(0, h * .877);
    if (h > 0) {
      face([b, c, c + drop, b + drop], shade(color, -.24));
      face([e, c, c + drop, e + drop], shade(color, -.1));
    }
    face([a, b, c, e], shade(color, .11));
  }

  void oval(Offset o, double w, double h, Color color) {
    canvas.drawOval(Rect.fromCenter(center: o, width: w, height: h), paintbrush..color = color);
  }

  void shadow(double x, double z, double w, double d) => oval(p(x, z, .018), w, d, const Color(0x33562748));
  void rear(double x, double y, double w, double h, Color color, {double z = .04}) {
    face([p(x, z, y), p(x + w, z, y), p(x + w, z, y + h), p(x, z, y + h)], color);
  }

  void left(double z, double y, double w, double h, Color color, {double x = .04}) {
    face([p(x, z, y), p(x, z + w, y), p(x, z + w, y + h), p(x, z, y + h)], color);
  }

  void shell() {
    final walls = hue(Fixture.walls), floor = hue(Fixture.floor);
    block(-.14, -.14, -.36, 6.68, 6.08, .3, navy);
    block(-.14, -.14, -.18, 6.68, 6.08, .175, oak);
    if (id(Fixture.floor) == 3) {
      for (int j = 0; j < 8; j++) {
        for (int i = 0; i < 9; i++) {
          block(i * .72, j * .735, 0, .723, .738, 0, (i + j).isEven ? floor : cream);
        }
      }
    } else {
      for (int j = 0; j < 14; j++) {
        for (int i = 0; i < 4; i++) {
          final x = i * 2.16 - (j % 3) * .72;
          final start = math.max(0.0, x);
          final end = math.min(6.48, x + 2.16);
          if (end > start) block(start, j * .42, 0, end - start - .012, .413, 0, shade(floor, -.026 * ((j + i * 3) % 5)));
        }
      }
    }
    block(-.14, -.14, 0, 6.68, .19, 3.32, walls);
    block(-.14, .05, 0, .19, 5.89, 3.32, shade(walls, -.09));
    block(-.15, -.15, 3.32, 6.7, .21, .07, cream);
    block(-.15, .04, 3.32, .21, 5.91, .07, cream);
    block(.05, .05, 0, 6.47, .11, .16, cream);
    block(.05, .05, 0, .11, 5.89, .16, cream);
    // A skyline in the window, lit by the same Moscow clock as the street.
    final sky = [const Color(0xff85ceef), const Color(0xffff9567), const Color(0xff383879)][light];
    block(1.56, .06, .87, 2.6, .07, 2.12, cream);
    rear(1.67, .98, 2.38, 1.91, sky, z: .135);
    oval(p(3.42, .14, 2.53), .37 * c, .38, light == 2 ? cream : gold);
    for (int i = 0; i < 8; i++) {
      final x = 1.67 + i * .297;
      final h = .43 + .13 * ((i * 3) % 5);
      rear(x, .98, .3, h, shade(sky, -.28 - (i % 3) * .1), z: .14);
      for (int j = 0; j < 3; j++) {
        rear(x + .08, 1.04 + .12 * j, .07, .06, light == 2 ? gold : cream, z: .145);
      }
    }
    rear(2.3, 1.4, .32, .75, shade(sky, -.47), z: .15);
    face([p(2.24, .15, 2.15), p(2.46, .15, 2.63), p(2.68, .15, 2.15)], navy);
    oval(p(2.46, .16, 2.64), .09, .09, gold);
    block(2.82, .15, .95, .07, .055, 1.99, cream);
    block(1.64, .15, 2.32, 2.42, .055, .07, cream);
    block(1.42, .04, .85, 2.9, .36, .1, cream);
    block(1.16, .22, 3.04, 3.4, .08, .07, wood);
    for (final k in [1.25, 3.94]) {
      for (int i = 0; i < 4; i++) {
        block(k + i * .118, .23, .42, .115, .08, 2.64, shade(hue(Fixture.sofa), i.isEven ? .14 : -.02));
      }
    }
    // A small wall clock and a removable framed print.
    oval(p(.07, 1.4, 2.45), .86 * s, .86, wood);
    oval(p(.1, 1.4, 2.45), .74 * s, .73, cream);
    left(1.38, 2.43, .05, .26, navy, x: .13);
    left(1.2, 2.43, .23, .05, navy, x: .13);
    if (id(Fixture.art) > 0) {
      final color = hue(Fixture.art);
      block(.08, 3.1, 1.41, .095, 1.87, 1.48, wood);
      left(3.16, 1.48, 1.75, 1.34, cream, x: .18);
      left(3.27, 1.59, 1.53, 1.12, color, x: .19);
      oval(p(.2, 4.4, 2.36), .34 * s, .33, gold);
      face([p(.2, 3.27, 1.59), p(.2, 3.81, 2.37), p(.2, 4.59, 1.59)], shade(color, -.35));
      face([p(.2, 3.83, 1.59), p(.2, 4.54, 2.14), p(.2, 4.8, 1.59)], navy);
    }
  }

  void carpet() {
    if (id(Fixture.carpet) == 0) return;
    final color = hue(Fixture.carpet);
    block(1.8, 1.87, .01, 3.3, 2.83, 0, color);
    block(1.91, 1.98, .012, 3.08, 2.61, 0, cream);
    block(1.97, 2.04, .014, 2.96, 2.49, 0, color);
    for (int j = 0; j < 3; j++) {
      for (int i = 0; i < 4; i++) {
        final x = 2.38 + i * .71, z = 2.49 + j * .8;
        face([p(x - .3, z, .02), p(x, z - .32, .02), p(x + .3, z, .02), p(x, z + .32, .02)], (i + j).isEven ? shade(color, .46) : shade(color, -.3));
        oval(p(x, z, .03), .11, .075, cream);
      }
    }
  }

  void sofa(double z) {
    final color = hue(Fixture.sofa);
    shadow(.98, z + 1.35, 2, .54);
    block(.35, z + .1, .04, .88, 2.56, .23, wood);
    block(.22, z, .22, 1.18, 2.75, .32, color);
    block(.22, z, .45, .32, 2.75, .77, color);
    for (int j = 0; j < 3; j++) {
      block(.55, z + .22 + j * .78, .51, .8, .76, .21, shade(color, .16));
      block(.51, z + .22 + j * .78, .71, .17, .76, .46, shade(color, .08));
    }
    for (double d in [0, 2.54]) {
      block(.32, z + d, .44, 1.09, .21, .47, color);
    }
    block(.7, z + 1.95, .68, .3, .42, .43, gold);
    block(.69, z + .43, .7, .27, .45, .38, cream);
  }

  void bed() {
    final color = hue(Fixture.bed);
    shadow(5.42, 1.66, 2.23, .64);
    block(4.59, .17, .08, 1.7, 2.65, .36, wood);
    block(4.54, .15, .12, 1.81, .19, 1.17, oak);
    block(4.6, .32, .44, 1.67, 2.5, .25, cream);
    for (final x in [4.68, 5.48]) {
      block(x, .39, .68, .72, .44, .17, Colors.white);
    }
    block(4.57, .97, .55, 1.74, 1.89, .22, color);
    block(4.56, 1, .76, 1.76, .24, .075, shade(color, .4));
    for (final d in [2.27, 2.51]) {
      block(4.56, d, .77, 1.76, .075, .012, cream);
    }
  }

  void lamp() {
    shadow(1.14, .74, .58, .18);
    block(.88, .5, .02, .47, .47, .11, navy);
    block(1.08, .69, .1, .065, .065, 1.92, wood);
    block(.79, .43, 1.73, .64, .62, .51, hue(Fixture.lamp));
    block(.75, .4, 1.68, .72, .68, .08, cream);
  }

  void shelves(double z) {
    final n = id(Fixture.books);
    if (n == 0) return;
    final color = hue(Fixture.books);
    block(.13, z, 0, .13, 1.18, .34 + n * .55, color);
    for (final d in [0, 1.12]) {
      block(.17, z + d, 0, .61, .075, .34 + n * .55, color);
    }
    for (int i = 0; i <= n; i++) {
      block(.16, z, .24 + i * .55, .65, 1.2, .09, color);
      if (i < n) {
        for (int j = 0; j < 6; j++) {
          block(.3, z + .11 + j * .155, .33 + i * .55, .4, .13, .29 + (j + i) % 3 * .06, [navy, gold, cream, hue(Fixture.sofa), hue(Fixture.bed)][(i + j) % 5]);
        }
      }
    }
  }

  void plant(double x, double z) {
    final n = id(Fixture.plants);
    if (n == 0) return;
    shadow(x, z, .79, .24);
    block(x - .23, z - .23, .025, .46, .46, .43, oak);
    block(x - .26, z - .26, .4, .52, .52, .1, cream);
    final y = n == 3 ? 1.52 : 1.01;
    block(x - .03, z - .03, .48, .06, .06, y - .46, wood);
    for (int j = 0; j < 8; j++) {
      final pos = p(x + .32 * math.cos(j * 2.3), z + .23 * math.sin(j * 2.3), y + j * .045);
      oval(pos, .43, n == 2 ? .25 : .48, Color.lerp(const Color(0xff177653), const Color(0xff89be53), j / 8)!);
      if (n > 1 && j % 2 == 1) oval(pos + const Offset(.04, -.08), .18, .2, hue(Fixture.plants));
    }
  }

  void table() {
    if (id(Fixture.table) == 0) return;
    final color = hue(Fixture.table);
    shadow(2.5, 3.16, 1.74, .5);
    for (final x in [2.08, 2.78]) {
      for (final z in [2.51, 3.76]) {
        block(x, z, .04, .1, .1, .48, wood);
      }
    }
    block(2, 2.38, .49, .98, 1.62, .13, color);
    block(2.16, 3.23, .63, .41, .52, .065, navy);
    block(2.18, 3.26, .69, .4, .49, .03, cream);
    block(2.4, 2.72, .62, .23, .23, .24, cream);
    block(2.45, 2.76, .86, .14, .14, .01, wood);
  }

  @override
  void paint(Canvas canvas, Size size) {
    this.canvas = canvas;
    final width = 6.7 * c + 6.1 * s;
    final depth = (6.7 * s + 6.1 * c) * .48;
    final k = math.min((size.width - 16) / width, (size.height - 18) / (depth + 3.43));
    if (k <= 0) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2 + 6);
    canvas.scale(k);
    canvas.translate((5.8 * s - 6.4 * c) / 2, (2.82 - depth) / 2);
    oval(p(3.1, 3, -1.4), width * .91, depth * .64, const Color(0x18573d97));
    shell();
    carpet();
    lamp();
    if (plan == 0) {
      shelves(1.11);
      sofa(2.82);
      plant(3.73, .87);
    } else {
      sofa(1.03);
      shelves(4.2);
      plant(1.65, 4.98);
    }
    bed();
    table();
    final pos = p(4.51, 4.12, .045);
    shadow(4.51, 4.12, .88, .24);
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(.9);
    Cast(canvas, look).human(null, angle: math.pi + .42);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Room old) => old.a != a || old.look != look || old.plan != plan || old.light != light || !listEquals(old.ids, ids);
}
