import 'package:flutter/material.dart';

import 'accent_catalog.dart';

/// A schematic side view. The dot locates the gesture described alongside
/// the drawing. For clusters it shows the initial position, not the release.
class MouthDiagram extends StatelessWidget {
  const MouthDiagram(this.place, {super.key});
  final Articulation place;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: 160 / 140,
      child: CustomPaint(painter: _Profile(place)),
    ),
  );
}

class _Profile extends CustomPainter {
  const _Profile(this.place);
  final Articulation place;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 160, size.height / 140);
    const outline = Color(0xff493172);
    const coral = Color(0xffeb6479);
    const spot = Color(0xff5838cc);
    const skin = Color(0xffffd4b8);
    final pen = Paint()
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    void shape(Path p, Color color, {double width = 2.5}) {
      canvas.drawPath(
        p,
        pen
          ..style = PaintingStyle.fill
          ..color = color,
      );
      if (width > 0) {
        canvas.drawPath(
          p,
          pen
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..color = outline,
        );
      }
    }

    final closed = place == Articulation.lips;
    final rounded = place == Articulation.rounded;
    final double lip = rounded ? 14 : 22;
    final double jaw = place == Articulation.lowVowel
        ? 10
        : closed
        ? -5
        : 0;
    final double gap = closed
        ? 0
        : rounded
        ? 4
        : 7 + jaw / 2;
    // Profile, nose and chin.
    shape(
      Path()
        ..moveTo(53, 8)
        ..cubicTo(50, 26, 37, 34, 23, 44)
        ..quadraticBezierTo(17, 51, 34, 54)
        ..lineTo(33, 66)
        ..lineTo(34, 84 + jaw)
        ..cubicTo(31, 95 + jaw, 24, 112 + jaw, 51, 113 + jaw)
        ..quadraticBezierTo(88, 109 + jaw, 91, 131)
        ..lineTo(144, 131)
        ..lineTo(144, 48)
        ..quadraticBezierTo(139, 8, 98, 8)
        ..close(),
      skin,
    );
    shape(
      Path()
        ..moveTo(41, 47)
        ..cubicTo(62, 20, 115, 16, 127, 45)
        ..quadraticBezierTo(102, 29, 66, 43)
        ..close(),
      const Color(0xffffad98),
      width: 0,
    );
    // White air passage beneath the palate.
    shape(
      Path()
        ..moveTo(31, 74 - gap)
        ..lineTo(49, 60)
        ..cubicTo(75, 34, 111, 39, 123, 61)
        ..quadraticBezierTo(126, 70, 130, 59)
        ..lineTo(131, 131)
        ..lineTo(102, 131)
        ..lineTo(87, 103 + jaw)
        ..lineTo(48, 94 + jaw)
        ..lineTo(31, 74 + gap)
        ..close(),
      Colors.white,
    );
    // Incisors and lips.
    shape(
      Path()
        ..moveTo(43, 60)
        ..lineTo(53, 56)
        ..lineTo(51, 68)
        ..quadraticBezierTo(43, 71, 43, 66)
        ..close(),
      Colors.white,
      width: 2,
    );
    shape(
      Path()
        ..moveTo(44, 91 + jaw)
        ..lineTo(44, 82 + jaw)
        ..quadraticBezierTo(49, 79 + jaw, 52, 82 + jaw)
        ..lineTo(54, 96 + jaw)
        ..close(),
      Colors.white,
      width: 2,
    );
    shape(
      Path()
        ..moveTo(42, 60)
        ..cubicTo(lip, 53, lip - 6, 74 - gap, lip + 4, 74 - gap)
        ..lineTo(42, 69)
        ..close(),
      coral,
    );
    shape(
      Path()
        ..moveTo(43, 80 + jaw)
        ..lineTo(lip + 4, 74 + gap)
        ..cubicTo(lip - 4, 85 + jaw, lip + 4, 96 + jaw, 43, 91 + jaw)
        ..close(),
      coral,
    );

    // Tip, arch and point of interest, in the same coordinates as the palate.
    final (tip, arch, point) = switch (place) {
      Articulation.lips => (const Offset(54, 78), const Offset(88, 70), const Offset(28, 74)),
      Articulation.rounded => (const Offset(55, 85), const Offset(100, 55), const Offset(18, 74)),
      Articulation.teeth => (const Offset(27, 74), const Offset(84, 74), const Offset(39, 74)),
      Articulation.ridge => (const Offset(56, 56), const Offset(90, 73), const Offset(56, 56)),
      Articulation.nearRidge => (const Offset(64, 64), const Offset(91, 74), const Offset(64, 64)),
      Articulation.blade => (const Offset(56, 69), const Offset(72, 52), const Offset(72, 52)),
      Articulation.palate => (const Offset(54, 81), const Offset(85, 49), const Offset(85, 49)),
      Articulation.velum => (const Offset(54, 85), const Offset(106, 51), const Offset(106, 51)),
      Articulation.throat => (const Offset(55, 85), const Offset(90, 75), const Offset(124, 111)),
      Articulation.lowVowel => (const Offset(55, 94), const Offset(94, 85), const Offset(94, 85)),
      Articulation.centralVowel => (const Offset(55, 84), const Offset(92, 56), const Offset(92, 56)),
    };
    shape(
      Path()
        ..moveTo(116, 131)
        ..cubicTo(116, 114, 132, arch.dy, arch.dx, arch.dy)
        ..cubicTo(arch.dx - 13, arch.dy, tip.dx + 8, tip.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(tip.dx - 8, tip.dy + 10, 63, 96 + jaw)
        ..quadraticBezierTo(103, 100 + jaw, 102, 131)
        ..close(),
      const Color(0xffff8997),
    );
    canvas.drawCircle(
      point,
      13,
      pen
        ..style = PaintingStyle.fill
        ..color = spot.withValues(alpha: .2),
    );
    canvas.drawCircle(point, 7.5, pen..color = Colors.white);
    canvas.drawCircle(point, 5, pen..color = spot);
  }

  @override
  bool shouldRepaint(_Profile oldDelegate) => oldDelegate.place != place;
}
