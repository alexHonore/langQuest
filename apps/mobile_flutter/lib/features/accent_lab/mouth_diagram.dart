import 'package:flutter/material.dart';

import '../../core/layout/motion.dart';
import '../../l10n/l10n.dart';
import 'accent_catalog.dart';

/// Show the approach, release and target position. One demonstration per
/// example, replayable on demand, with a stable resting view for inspection.
class MouthDiagram extends StatefulWidget {
  const MouthDiagram(this.place, {super.key});
  final Articulation place;
  @override
  State<MouthDiagram> createState() => _MouthDiagramState();
}

class _MouthDiagramState extends State<MouthDiagram> with SingleTickerProviderStateMixin {
  late final _movement = AnimationController(vsync: this, duration: const Duration(milliseconds: 2050));
  bool? _reduce;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduce == context.reduceMotion) return;
    _reduce = context.reduceMotion;
    if (_reduce!) {
      _movement.value = 1;
    } else {
      _movement.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _movement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = AspectRatio(
      aspectRatio: 160 / 140,
      child: RepaintBoundary(child: CustomPaint(painter: _Profile(widget.place, _movement))),
    );
    if (context.reduceMotion) return profile;
    return Semantics(
      button: true,
      label: context.l10n.labMovement,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _movement.forward(from: 0),
        child: Stack(
          children: [
            profile,
            const Positioned(bottom: 0, left: 0, child: Icon(Icons.replay_rounded, size: 18, color: Color(0xff5838cc))),
          ],
        ),
      ),
    );
  }
}

class _Profile extends CustomPainter {
  _Profile(this.place, this.movement) : super(repaint: movement);
  final Animation<double> movement;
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

    final t = movement.value;
    final amount = Curves.easeInOut.transform(
      t < .34
          ? t / .34
          : t < .5
          ? 1
          : t < .72
          ? (.72 - t) / .22
          : ((t - .72) / .28).clamp(0, 1),
    );
    final closed = place == Articulation.lips;
    final rounded = place == Articulation.rounded;
    final double lip = rounded ? 22 - amount * 8 : 22;
    final double jaw = place == Articulation.lowVowel
        ? 10 * amount
        : closed
        ? -5 * amount
        : 0;
    final double gap = closed
        ? 7 * (1 - amount)
        : rounded
        ? 7 - 3 * amount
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
        ..lineTo(lip + 4 + (place == Articulation.labiodental ? 18 * amount : 0), 74 + gap - (place == Articulation.labiodental ? 12 * amount : 0))
        ..cubicTo(lip - 4, 85 + jaw, lip + 4, 96 + jaw, 43, 91 + jaw)
        ..close(),
      coral,
    );

    // Tip, arch and point of interest, in the same coordinates as the palate.
    final (targetTip, targetArch, point) = switch (place) {
      Articulation.labiodental => (const Offset(54, 82), const Offset(88, 73), const Offset(44, 69)),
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
    final tip = Offset.lerp(const Offset(58, 84), targetTip, amount)!;
    final arch = Offset.lerp(const Offset(90, 77), targetArch, amount)!;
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
      8 + 5 * amount,
      pen
        ..style = PaintingStyle.fill
        ..color = spot.withValues(alpha: .2),
    );
    canvas.drawCircle(point, 7.5, pen..color = Colors.white);
    canvas.drawCircle(point, 5, pen..color = spot);
  }

  @override
  bool shouldRepaint(_Profile oldDelegate) => oldDelegate.place != place || oldDelegate.movement != movement;
}
