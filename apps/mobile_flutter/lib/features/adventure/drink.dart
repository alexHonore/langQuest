import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/layout/motion.dart';

/// The drink served in the second visit reflects the learner's actual order.
class Drink extends StatelessWidget {
  const Drink({super.key, required this.large, required this.iced, required this.milk, required this.sugar, this.juice = false});
  final bool large, iced, milk, sugar, juice;
  @override
  Widget build(BuildContext context) {
    final animate = !context.reduceMotion && !iced && !juice;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animate ? 0 : 1, end: 1),
      duration: animate ? const Duration(milliseconds: 3400) : Duration.zero,
      curve: Curves.easeOut,
      builder: (context, progress, child) => CustomPaint(
        size: Size.square(large ? 124 : 96),
        painter: _CupPainter(juice: juice, iced: iced || juice, milk: milk, sugar: sugar, progress: progress),
      ),
    );
  }
}

class _CupPainter extends CustomPainter {
  const _CupPainter({required this.juice, required this.iced, required this.milk, required this.sugar, required this.progress});
  final bool iced, milk, sugar, juice;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 108;
    canvas.scale(scale);
    void oval(double x, double y, double w, double h, Color color) => canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h), Paint()..color = color);
    void stroke(Path path, Color color, double width) => canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    oval(54, 93, 102, 18, const Color(0x330e1344));
    oval(54, 89, 99, 22, const Color(0xffb5afa9));
    oval(54, 86, 101, 22, const Color(0xfffffcf4));
    oval(53, 86, 77, 14, const Color(0xffe5dacf));
    final top = iced ? 21.0 : 42.0;
    final bounds = Rect.fromLTRB(16, top, 80, 87);
    if (!iced) {
      final handle = Path()
        ..moveTo(74, 52)
        ..cubicTo(104, 37, 100, 77, 70, 72);
      stroke(handle, const Color(0xffa23435), 10);
      stroke(handle.shift(const Offset(0, -1.5)), const Color(0xffffa17b), 7);
      for (int i = 0; i < 3; i++) {
        final x = 31 + i * 16.0;
        final wave = math.sin(progress * math.pi * 4 + i) * 6;
        stroke(
          Path()
            ..moveTo(x, 32)
            ..cubicTo(x + wave, 21, x - wave, 18, x, 6 + i * 3),
          const Color(0xcfffffff),
          3.2,
        );
      }
    }
    final cup = Path()
      ..moveTo(16, top)
      ..quadraticBezierTo(iced ? 22 : 17, 78, 32, 85)
      ..quadraticBezierTo(49, 91, 65, 85)
      ..quadraticBezierTo(iced ? 74 : 80, 78, 80, top)
      ..close();
    final colors = juice
        ? const [Color(0xffe37215), Color(0xffffc23c), Color(0xfff08a12)]
        : iced
        ? const [Color(0xff96d7f2), Color(0xffd5fbff), Color(0xff65a8d1)]
        : const [Color(0xffd24741), Color(0xffff8d63), Color(0xffaf332e)];
    canvas.drawPath(cup, Paint()..shader = LinearGradient(colors: colors, stops: const [0, .32, 1]).createShader(bounds));
    oval(48, top, 65, 18, const Color(0xfffff8e9));
    oval(
      48,
      top + 1,
      57,
      13,
      juice
          ? const Color(0xfffea52d)
          : milk
          ? const Color(0xffd6a068)
          : const Color(0xff532821),
    );
    if (iced) {
      stroke(
        Path()
          ..moveTo(58, top)
          ..lineTo(69, 2),
        const Color(0xffe25964),
        5,
      );
      if (juice) {
        oval(19, 18, 35, 35, const Color(0xffff931d));
        oval(19, 18, 31, 31, Colors.white);
        oval(19, 18, 27, 27, const Color(0xffff9815));
        for (var i = 0; i < 8; i++) {
          final angle = math.pi * i / 4;
          stroke(
            Path()
              ..moveTo(19, 18)
              ..relativeLineTo(14 * math.cos(angle), 14 * math.sin(angle)),
            Colors.white,
            1.2,
          );
        }
      } else {
        for (final point in const [Offset(29, 17), Offset(42, 14), Offset(53, 21)]) {
          canvas.drawRRect(RRect.fromRectAndRadius(point & const Size(12, 10), const Radius.circular(3)), Paint()..color = const Color(0xd9c4f4ff));
        }
      }
    } else if (milk) {
      oval(46, top, 28, 7, const Color(0xffffe9c5));
      oval(46, top + 1, 17, 4, const Color(0xffd9a66b));
    }
    stroke(
      Path()
        ..moveTo(24, top + 13)
        ..relativeLineTo(2, 10),
      const Color(0x83ffffff),
      3,
    );
    if (sugar) {
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(72, 77, 15, 14), const Radius.circular(3)), Paint()..color = const Color(0xffc3d2e6));
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(72, 75, 15, 12), const Radius.circular(3)), Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_CupPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.milk != milk || oldDelegate.iced != iced || oldDelegate.sugar != sugar || oldDelegate.juice != juice;
}
