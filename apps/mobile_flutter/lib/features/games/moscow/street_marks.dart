import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'neighborhood.dart';

/// Where the next step happens: the place on the ground, how high the pin
/// floats above it, and whether the step can already be done from here.
typedef MarkedSpot = ({Offset at, double height, bool ready});

/// A gold pin over the person or place the next step needs. It is drawn with
/// the street camera, so it stays on its target as the player walks. When the
/// target is out of view, a chevron on the nearest edge says which way to
/// turn. The arrow in the top card was the only pointer, and nothing in the
/// street said which of five residents was the one to find.
class StreetMarker extends StatelessWidget {
  const StreetMarker(this.world, this.spot, {super.key});
  final Neighborhood world;
  final MarkedSpot? Function() spot;
  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(size: Size.infinite, painter: _Marker(world, spot, pad.top + 176, pad.bottom + 178)),
      ),
    );
  }
}

class _Marker extends CustomPainter {
  _Marker(this.world, this.spot, this.top, this.bottom) : super(repaint: world);
  final Neighborhood world;
  final MarkedSpot? Function() spot;
  // The band the pin stays in, clear of the cards above and the buttons below.
  final double top, bottom;
  static const gold = Color(0xffffc247), night = Color(0xff251d50);

  @override
  void paint(Canvas canvas, Size size) {
    final target = spot();
    if (target == null || size.isEmpty || world.flat != null) return;
    final camera = StreetCamera(size, world);
    final depth = camera.depth(target.at);
    final p = camera.point(target.at, target.height);
    final moving = !world.reduced && !target.ready;
    if (depth > .6 && p.dx > 24 && p.dx < size.width - 24) {
      final bob = moving ? math.sin(world.time * 4.2) * 4 : 0.0;
      final scale = (camera.focal / depth / 62).clamp(.8, 1.3);
      _pin(canvas, Offset(p.dx, p.dy.clamp(top, math.max(top, size.height - bottom)) + bob), scale);
      return;
    }
    // Behind the camera the projection flips. The side is still right.
    final right = camera.side(target.at) > 0;
    final pulse = moving ? (.5 + .5 * math.sin(world.time * 4.2)) : 0.0;
    _chevron(canvas, Offset(right ? size.width - 26 - pulse * 4 : 26 + pulse * 4, size.height * .45), right);
  }

  void _pin(Canvas canvas, Offset tip, double k) {
    final r = 11.0 * k;
    final center = tip - Offset(0, r * 2.15);
    final shape = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(center.dx - r * .82, center.dy + r * .58)
      ..arcToPoint(Offset(center.dx + r * .82, center.dy + r * .58), radius: Radius.circular(r), largeArc: true)
      ..close();
    canvas.drawShadow(shape, const Color(0xcc000000), 3, false);
    canvas.drawPath(shape, Paint()..color = gold);
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * k
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
    canvas.drawCircle(center, r * .36, Paint()..color = night);
  }

  void _chevron(Canvas canvas, Offset c, bool right) {
    canvas.drawCircle(c, 19, Paint()..color = const Color(0x55000000));
    canvas.drawCircle(c, 17, Paint()..color = gold);
    canvas.drawCircle(
      c,
      17,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = Colors.white,
    );
    final d = right ? 1.0 : -1.0;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 3.5 * d, c.dy - 7)
        ..lineTo(c.dx + 4.5 * d, c.dy)
        ..lineTo(c.dx - 3.5 * d, c.dy + 7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = night,
    );
  }

  @override
  bool shouldRepaint(_Marker old) => true;
}

/// The stick under the thumb: a ring where the finger went down and a knob
/// that follows it. The stick was invisible, so nothing showed that a drag
/// had been taken, how far it reached, or when a walk became a run.
class ThumbRing extends StatelessWidget {
  const ThumbRing(this.thumb, {super.key});
  // Where the finger went down and where it is now, in this widget's space.
  final ValueListenable<(Offset, Offset)?> thumb;
  static const reach = 46.0;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: ValueListenableBuilder(
        valueListenable: thumb,
        builder: (context, value, _) {
          if (value == null) return const SizedBox.expand();
          return CustomPaint(size: Size.infinite, painter: _Thumb(value.$1, value.$2 - value.$1));
        },
      ),
    ),
  );
}

class _Thumb extends CustomPainter {
  _Thumb(this.origin, this.pull);
  final Offset origin, pull;
  @override
  void paint(Canvas canvas, Size size) {
    final far = pull.distance;
    final running = far > Neighborhood.runFrom;
    final knob = far <= ThumbRing.reach ? pull : pull / far * ThumbRing.reach;
    canvas.drawCircle(origin, ThumbRing.reach, Paint()..color = const Color(0x24ffffff));
    canvas.drawCircle(
      origin,
      ThumbRing.reach,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x99ffffff),
    );
    canvas.drawCircle(origin + knob, running ? 19 : 16, Paint()..color = running ? const Color(0xf2ffc247) : const Color(0xe6ffffff));
  }

  @override
  bool shouldRepaint(_Thumb old) => old.origin != origin || old.pull != pull;
}
