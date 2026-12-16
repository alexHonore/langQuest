import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'neighborhood.dart';

/// Perspective projection of flat-shaded faces. Quads are clipped to the
/// near plane in view space, then submitted in batches in painter order.
class Projection {
  Projection(this.canvas, this.camera, this.batch);
  final Canvas canvas;
  final StreetCamera camera;
  final FaceBuffer batch;
  static const _near = .16;
  double get eyeX => camera.target.dx - camera.distance * camera.sin;
  double get eyeZ => camera.target.dy - camera.distance * camera.cos;

  void face(int color, Offset a, double h, Offset b, double l) {
    // A vertical panel connecting two ground points.
    final za = camera.depth(a), zb = camera.depth(b);
    if (za < _near && zb < _near) return;
    if (za < _near) a = Offset.lerp(a, b, (_near - za) / (zb - za))!;
    if (zb < _near) b = Offset.lerp(b, a, (_near - zb) / (za - zb))!;
    final p = camera.point(a, h), q = camera.point(b, h);
    if (p.dx < 0 && q.dx < 0 || p.dx > camera.size.width && q.dx > camera.size.width) return;
    batch.quad(canvas, color, p, q, camera.point(b, l), camera.point(a, l));
  }

  void plane(int color, Rect r, double y) {
    final a = r.topLeft, b = r.topRight, c = r.bottomRight, d = r.bottomLeft;
    if (camera.depth(a) >= _near && camera.depth(b) >= _near && camera.depth(c) >= _near && camera.depth(d) >= _near) {
      batch.quad(canvas, color, camera.point(a, y), camera.point(b, y), camera.point(c, y), camera.point(d, y));
      return;
    }
    final clipped = <Offset>[];
    var prev = d;
    for (final p in [a, b, c, d]) {
      final z = camera.depth(p), last = camera.depth(prev);
      if ((z >= _near) != (last >= _near)) clipped.add(camera.point(Offset.lerp(prev, p, (_near - last) / (z - last))!, y));
      if (z >= _near) clipped.add(camera.point(p, y));
      prev = p;
    }
    for (int i = 2; i < clipped.length; i++) {
      batch.triangle(canvas, color, clipped[0], clipped[i - 1], clipped[i]);
    }
  }

  void box(Rect r, double y, double top, int color, {int? side, int? lid}) {
    final shadow = side ?? ((color & 0xfefefe) >> 1) + ((color & 0xfcfcfc) >> 2) + 0x090515;
    if (eyeX < r.left) face(shadow, r.topLeft, top, r.bottomLeft, y);
    if (eyeX > r.right) face(shadow, r.topRight, top, r.bottomRight, y);
    if (eyeZ < r.top) face(color, r.topLeft, top, r.topRight, y);
    if (eyeZ > r.bottom) face(color, r.bottomLeft, top, r.bottomRight, y);
    if (top < camera.eye) plane(lid ?? color, r, top);
    if (y > camera.eye) plane(shadow, r, y);
  }

  void flush() => batch.flush(canvas);
}

/// Storage belongs to one viewport. It is reused on every frame, including
/// after a flush between the background, actors and foreground props.
class FaceBuffer {
  final _xy = Float32List(24576);
  final _colors = Int32List(12288);
  final _paint = Paint()..isAntiAlias = false;
  int _n = 0;
  void _v(Offset p, int color) {
    _xy[2 * _n] = p.dx;
    _xy[2 * _n + 1] = p.dy;
    _colors[_n++] = color | 0xff000000;
  }

  void triangle(Canvas canvas, int color, Offset a, Offset b, Offset c) {
    if (_n + 3 > _colors.length) flush(canvas);
    _v(a, color);
    _v(b, color);
    _v(c, color);
  }

  void quad(Canvas canvas, int color, Offset a, Offset b, Offset c, Offset d) {
    triangle(canvas, color, a, b, c);
    triangle(canvas, color, c, d, a);
  }

  void flush(Canvas canvas) {
    if (_n == 0) return;
    final mesh = ui.Vertices.raw(ui.VertexMode.triangles, Float32List.sublistView(_xy, 0, _n * 2), colors: Int32List.sublistView(_colors, 0, _n));
    canvas.drawVertices(mesh, BlendMode.src, _paint);
    mesh.dispose();
    _n = 0;
  }
}

/// A sign is projected onto its actual façade, including the converging
/// top and bottom edges when it is viewed from the side.
void sign(Canvas canvas, StreetCamera c, Offset a, Offset b, double top, double height, String text, int color) {
  if (c.depth(a) < .3 || c.depth(b) < .3) return;
  final label = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: text,
      style: TextStyle(fontFamily: 'serif', color: Color(0xff000000 | color), fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: 2),
    ),
  )..layout();
  final z = c.depth(a), dz = (c.depth(b) - z) / label.width;
  final x = c.side(a), dx = (c.side(b) - x) / label.width;
  final f = c.focal, m = c.size.width * .5;
  final matrix = Float64List.fromList([
    f * dx + m * dz,
    c.horizon * dz,
    0,
    dz,
    0,
    f * height / math.max(1, label.height),
    0,
    0,
    0,
    0,
    1,
    0,
    f * x + m * z,
    c.horizon * z + f * (c.eye - top),
    0,
    z,
  ]);
  canvas.save();
  canvas.transform(matrix);
  label.paint(canvas, Offset.zero);
  canvas.restore();
  label.dispose();
}
