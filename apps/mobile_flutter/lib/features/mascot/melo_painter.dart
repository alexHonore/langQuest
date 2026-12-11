import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'melo_model.dart';

/// Melo drawn as a soft, rounded figure: no outlines, volume from light (a key light from the upper left, a rim on the
/// right, a shadow under him). Everything that moves is a parameter, so the widget animates him and he answers a
/// touch: breathing, blinking, the eyes' gaze, the tail, a hop's squash, the wave of an arm, twinkles.
///
/// Drawn in a 120 × 120 space; soft shadows and highlights are gradients, not blurs, so a frame stays cheap.
class MeloPainter extends CustomPainter {
  MeloPainter({
    required this.state,
    required this.tint,
    required this.breath,
    required this.blink,
    required this.tailWag,
    required this.leftGaze,
    required this.rightGaze,
    this.mouthOpen = 0.0,
    this.tongueFlick = 0.0,
    this.squash = 0.0,
    this.lift = 0.0,
    this.joy = 0.0,
    this.loop = 0.25,
  });

  final MeloState state;
  final MeloTint tint;

  /// 0–1 through a breath.
  final double breath;

  /// 0 (open) – 1 (closed).
  final double blink;

  /// −1 – 1.
  final double tailWag;

  /// Where each eye looks, −1 – 1 on both axes (a chameleon's eyes move on their own).
  final Offset leftGaze;
  final Offset rightGaze;

  /// 0–1, the mouth following a voice.
  final double mouthOpen;
  final double tongueFlick;

  /// How flattened he is: 0–1 landing from a hop or under a finger, below 0 stretched in the air.
  final double squash;

  /// 0–1, how far off the ground a hop has him (his shadow stays below, and thins).
  final double lift;

  /// 0–1, a moment of delight (after a poke): the eyes smile whatever the mood.
  final double joy;

  /// 0–1, the phase of what repeats: a waving arm, twinkles, thought bubbles.
  final double loop;

  /// How high a hop takes him, in the 120-unit space.
  static const _hopHeight = 15.0;

  static const _ink = Color(0xFF231A3F);
  static const _shadow = Color(0xFF1B1640);

  static final Path _body = Path()
    ..moveTo(60, 22)
    ..cubicTo(76, 22, 88, 34, 88, 49)
    ..cubicTo(88, 61, 94, 73, 93, 85)
    ..cubicTo(92, 99, 77, 106, 60, 106)
    ..cubicTo(43, 106, 28, 99, 27, 85)
    ..cubicTo(26, 73, 32, 61, 32, 49)
    ..cubicTo(32, 34, 44, 22, 60, 22)
    ..close();
  static const _bodyBounds = Rect.fromLTRB(27, 22, 93, 106);

  static final Path _crest = Path()
    ..moveTo(42, 34)
    ..cubicTo(43, -3, 77, -3, 78, 34)
    ..close();

  Color get _hi => Color.lerp(tint.body, Colors.white, 0.42)!;
  Color get _mid => tint.body;
  Color get _lo => tint.bodyShade;
  Color get _deep => Color.lerp(tint.bodyShade, Colors.black, 0.28)!;

  bool get _smiling => joy > 0.3 || state == MeloState.happy || state == MeloState.celebrate;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 120.0;
    canvas.save();
    canvas.translate((size.width - 120 * scale) / 2, (size.height - 120 * scale) / 2);
    canvas.scale(scale);

    // The shadow he stands on stays on the ground while he breathes, squashes and hops.
    _softOval(
      canvas,
      Rect.fromCenter(center: const Offset(60, 107), width: (74 + squash * 10) * (1 - lift * 0.3), height: 15 * (1 - lift * 0.3)),
      _shadow,
      0.42 - lift * 0.16,
    );

    // Squash and stretch about his feet; a breath lifts him a little.
    final sx = 1 + squash * 0.10 - breath * 0.006;
    final sy = 1 - squash * 0.13 + breath * 0.022;
    canvas.translate(0, -lift * _hopHeight);
    canvas.translate(60, 106);
    canvas.scale(sx, sy);
    canvas.translate(-60, -106);

    _drawTail(canvas);
    _drawCrest(canvas);
    _drawFeet(canvas);
    final arms = _arms();
    _drawArm(canvas, arms.$1);
    _drawBody(canvas);
    _drawArm(canvas, arms.$2);
    if (_smiling || state == MeloState.welcome) _drawCheeks(canvas);
    _drawMouth(canvas);
    _drawEye(canvas, const Offset(39.5, 50), leftGaze);
    _drawEye(canvas, const Offset(80.5, 50), rightGaze);
    canvas.restore();

    // What floats around him neither squashes nor hops with him.
    canvas.save();
    canvas.translate((size.width - 120 * scale) / 2, (size.height - 120 * scale) / 2);
    canvas.scale(scale);
    _drawExtras(canvas);
    canvas.restore();
  }

  // ---- parts ----

  void _drawTail(Canvas canvas) {
    final w = tailWag;
    final tail = Path()
      ..moveTo(82, 92)
      ..cubicTo(96 + w * 2, 104, 112 + w * 3, 96 - w * 2, 109 + w * 3, 82 - w * 3)
      ..cubicTo(107 + w * 3, 72 - w * 3, 94 + w * 2, 72 - w * 2, 94 + w * 2, 81 - w * 2)
      ..cubicTo(94 + w * 2, 87 - w * 2, 101 + w * 2, 87 - w * 2, 101 + w * 2, 83 - w * 2);
    canvas.drawPath(
      tail,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_mid, _deep],
        ).createShader(const Rect.fromLTRB(80, 70, 114, 104)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(84, 90.5)
        ..cubicTo(96 + w * 2, 100, 108 + w * 3, 94 - w * 2, 106.5 + w * 3, 83 - w * 3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.26),
    );
  }

  void _drawCrest(Canvas canvas) {
    final hi = Color.lerp(tint.crest, Colors.white, 0.5)!;
    final lo = Color.lerp(tint.crest, Colors.black, 0.16)!;
    canvas.drawPath(
      _crest,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.5),
          radius: 0.9,
          colors: [hi, tint.crest, lo],
          stops: const [0, 0.5, 1],
        ).createShader(const Rect.fromLTRB(42, 5, 78, 34)),
    );
    canvas.save();
    canvas.translate(53, 13);
    canvas.rotate(-0.56);
    _softOval(canvas, Rect.fromCenter(center: Offset.zero, width: 14, height: 6.4), Colors.white, 0.7);
    canvas.restore();
  }

  void _drawFeet(Canvas canvas) {
    for (final x in const [45.0, 52.0, 68.0, 75.0]) {
      _ball(canvas, Offset(x, x == 45 || x == 75 ? 103.5 : 104.2), 5.2);
    }
  }

  /// A limb or foot: a little sphere lit from the upper left.
  void _ball(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 0.95,
          colors: [_mid, _lo, _deep],
          stops: const [0, 0.7, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  /// Both arms as (far, near): shoulder, bend and hand of each, for the mood of the moment.
  ((Offset, Offset, Offset), (Offset, Offset, Offset)) _arms() {
    const leftDown = (Offset(31, 72), Offset(23, 80), Offset(26, 89));
    const rightDown = (Offset(89, 72), Offset(97, 80), Offset(94, 89));
    final swing = math.sin(loop * 2 * math.pi);
    switch (state) {
      case MeloState.celebrate:
        return (
          (const Offset(31, 70), const Offset(17, 64), Offset(12 - swing, 54 - swing * 2)),
          (const Offset(89, 70), const Offset(103, 64), Offset(108 + swing, 54 + swing * 2)),
        );
      case MeloState.happy:
        return ((const Offset(31, 71), const Offset(19, 70), Offset(14, 62 - swing)), (const Offset(89, 71), const Offset(101, 70), Offset(106, 62 + swing)));
      case MeloState.welcome:
        // The near arm waves.
        return (leftDown, (const Offset(89, 70), Offset(103 + swing * 1.5, 66), Offset(106 + swing * 4, 54 - swing.abs())));
      case MeloState.thinking:
        // A hand at the chin.
        return (leftDown, (const Offset(89, 73), const Offset(95, 85), Offset(72.5, 79.5 + swing * 0.6)));
      case MeloState.error:
        // "You've got this": one arm lifted.
        return (leftDown, (const Offset(89, 71), const Offset(102, 72), Offset(104, 61 - swing)));
      case MeloState.curious:
        return (
          (const Offset(31, 72), const Offset(22, 78), const Offset(24, 87)),
          (const Offset(89, 72), const Offset(99, 76), Offset(100, 66 + swing * 0.8)),
        );
      case MeloState.companion:
        return (leftDown, rightDown);
    }
  }

  void _drawArm(Canvas canvas, (Offset, Offset, Offset) arm) {
    final (shoulder, bend, hand) = arm;
    final path = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(bend.dx, bend.dy, hand.dx, hand.dy);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_mid, _deep],
        ).createShader(Rect.fromPoints(shoulder, hand).inflate(8)),
    );
    _ball(canvas, hand, 5.4);
  }

  void _drawBody(Canvas canvas) {
    canvas.drawPath(
      _body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.24, -0.48),
          radius: 0.82,
          colors: [_hi, _mid, _lo, _deep],
          stops: const [0, 0.42, 0.86, 1],
        ).createShader(_bodyBounds),
    );
    canvas.save();
    canvas.clipPath(_body);
    // Where he meets the ground, and the light catching his far side.
    _softOval(canvas, const Rect.fromLTRB(16, 94, 104, 130), _deep, 0.6);
    _softOval(canvas, const Rect.fromLTRB(86, 34, 104, 98), Colors.white, 0.3);
    // Belly.
    const belly = Rect.fromLTRB(40.5, 73, 79.5, 101);
    canvas.drawOval(
      belly,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.16, -0.4),
          radius: 0.78,
          colors: [Colors.white, Color.lerp(tint.belly, Colors.white, 0.35)!, Color.lerp(tint.belly, tint.bodyShade, 0.22)!],
          stops: const [0, 0.55, 1],
        ).createShader(belly),
    );
    // The two saffron bands on his flanks.
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = tint.crest.withValues(alpha: 0.9);
    canvas.drawPath(
      Path()
        ..moveTo(32.5, 66)
        ..quadraticBezierTo(41, 74, 35, 86),
      band,
    );
    canvas.drawPath(
      Path()
        ..moveTo(87.5, 66)
        ..quadraticBezierTo(79, 74, 85, 86),
      band,
    );
    // The key light on his brow.
    canvas.translate(46, 31);
    canvas.rotate(-0.52);
    _softOval(canvas, Rect.fromCenter(center: Offset.zero, width: 26, height: 12), Colors.white, 0.62);
    canvas.restore();
  }

  void _drawCheeks(Canvas canvas) {
    final blush = Color.lerp(tint.cheek, Colors.white, 0.12)!;
    _softOval(canvas, Rect.fromCenter(center: const Offset(41.5, 68), width: 13, height: 8), blush, 0.7);
    _softOval(canvas, Rect.fromCenter(center: const Offset(78.5, 68), width: 13, height: 8), blush, 0.7);
  }

  void _drawMouth(Canvas canvas) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..color = _ink;
    final inside = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, -0.6),
        radius: 0.9,
        colors: [Color(0xFF5A1E3A), Color(0xFF2B0F22)],
      ).createShader(const Rect.fromLTRB(46, 68, 74, 90));
    const tongue = Color(0xFFFF7E93);

    // A voice opens the mouth, whatever the mood.
    if (mouthOpen > 0.06) {
      final h = 3 + mouthOpen * 5.5;
      canvas.drawOval(Rect.fromCenter(center: const Offset(60, 74.5), width: 11 + mouthOpen * 3, height: h * 2), inside);
      if (mouthOpen > 0.4) canvas.drawOval(Rect.fromCenter(center: Offset(60, 74.5 + h * 0.55), width: 7, height: h * 0.7), Paint()..color = tongue);
      return;
    }
    if (_smiling || state == MeloState.welcome) {
      // An open smile; the tongue shows, and flicks out on a hop.
      final big = state == MeloState.celebrate || joy > 0.3 ? 1.0 : 0.72;
      final depth = 69 + 20 * big;
      canvas.drawPath(
        Path()
          ..moveTo(46, 69)
          ..quadraticBezierTo(60, depth, 74, 69)
          ..quadraticBezierTo(60, 74.5, 46, 69)
          ..close(),
        inside,
      );
      final t = 77.4 + (big - 1) * 3;
      canvas.drawPath(
        Path()
          ..moveTo(53.5, t)
          ..quadraticBezierTo(60, t + 7.4 * big + tongueFlick * 5, 66.5, t)
          ..quadraticBezierTo(60, t - 2.8, 53.5, t)
          ..close(),
        Paint()..color = tongue,
      );
      return;
    }
    switch (state) {
      case MeloState.curious:
        canvas.drawOval(Rect.fromCenter(center: const Offset(60, 74), width: 8.5, height: 9.5), inside);
      case MeloState.thinking:
        // A mouth pulled to one side.
        canvas.drawPath(
          Path()
            ..moveTo(54, 73.6)
            ..quadraticBezierTo(60, 75.6, 66.5, 71.8),
          line,
        );
      case MeloState.error:
        // A small, kind, lopsided smile: a mistake is nothing to frown at.
        canvas.drawPath(
          Path()
            ..moveTo(50, 72)
            ..quadraticBezierTo(59, 78, 70, 70.5),
          line,
        );
      default:
        canvas.drawPath(
          Path()
            ..moveTo(48, 71)
            ..quadraticBezierTo(60, 80, 72, 71),
          line,
        );
    }
  }

  void _drawEye(Canvas canvas, Offset c, Offset gaze) {
    // The turret the eye sits in.
    const turret = 14.4;
    canvas.drawCircle(
      c,
      turret,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.45),
          radius: 0.95,
          colors: [_mid, _lo, _deep],
          stops: const [0, 0.72, 1],
        ).createShader(Rect.fromCircle(center: c, radius: turret)),
    );
    _softOval(canvas, Rect.fromCenter(center: c + const Offset(-4, -8), width: 13, height: 6.5), Colors.white, 0.5);

    final eye = c + const Offset(0, 0.4);
    const r = 10.8;
    if (_smiling) {
      // Eyes closed in a smile.
      canvas.drawCircle(eye, r, Paint()..color = _hi.withValues(alpha: 0.6));
      canvas.drawPath(
        Path()
          ..moveTo(eye.dx - 6.6, eye.dy + 2.4)
          ..quadraticBezierTo(eye.dx, eye.dy - 7.4, eye.dx + 6.6, eye.dy + 2.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.3
          ..strokeCap = StrokeCap.round
          ..color = _ink,
      );
      return;
    }
    final eyeRect = Rect.fromCircle(center: eye, radius: r);
    canvas.drawCircle(
      eye,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.24, -0.4),
          radius: 0.8,
          colors: [Colors.white, Color(0xFFF4F7FB), Color(0xFFC9D3E2)],
          stops: [0, 0.7, 1],
        ).createShader(eyeRect),
    );
    final wide = state == MeloState.curious;
    final pr = wide ? 7.0 : 6.3;
    // Thinking, he looks up at the thought.
    final look = state == MeloState.thinking ? Offset(gaze.dx * 0.4 + 0.7, gaze.dy * 0.4 - 0.75) : gaze;
    final p = eye + Offset(look.dx.clamp(-1.0, 1.0) * 3.4, look.dy.clamp(-1.0, 1.0) * 3.0 + 0.4);
    canvas.save();
    canvas.clipPath(Path()..addOval(eyeRect));
    canvas.drawCircle(
      p,
      pr,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.2, -0.36),
          radius: 0.8,
          colors: [Color(0xFF4A3B7A), Color(0xFF231A3F), Color(0xFF110B24)],
          stops: [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: p, radius: pr)),
    );
    canvas.drawCircle(p + const Offset(-2.2, -2.2), 2.3, Paint()..color = Colors.white);
    canvas.drawCircle(p + const Offset(2.3, 2.3), 1, Paint()..color = Colors.white.withValues(alpha: 0.75));
    // The lid: half down while thinking, a touch down when kind, all the way in a blink.
    final rest = switch (state) {
      MeloState.thinking => 0.2,
      MeloState.error => 0.16,
      _ => 0.0,
    };
    final lid = rest + (1 - rest) * blink;
    if (lid > 0.02) {
      // The lid is a dome of his own skin coming down, its edge a soft curve; shut, it leaves a lash line.
      final edge = eye.dy - r + r * 2 * lid;
      final sag = 3.4 * (1 - (lid * 2 - 1).abs());
      final cover = Path()
        ..moveTo(eye.dx - r - 1, eye.dy - r - 1)
        ..lineTo(eye.dx + r + 1, eye.dy - r - 1)
        ..lineTo(eye.dx + r + 1, edge - sag)
        ..quadraticBezierTo(eye.dx, edge + sag, eye.dx - r - 1, edge - sag)
        ..close();
      canvas.drawPath(
        cover,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.5),
            radius: 1.05,
            colors: [_hi, _mid, _lo],
            stops: const [0, 0.5, 1],
          ).createShader(eyeRect),
      );
      canvas.drawPath(
        Path()
          ..moveTo(eye.dx - r - 1, edge - sag)
          ..quadraticBezierTo(eye.dx, edge + sag, eye.dx + r + 1, edge - sag),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = _deep.withValues(alpha: 0.5),
      );
      final shut = ((lid - 0.72) / 0.28).clamp(0.0, 1.0);
      if (shut > 0) {
        canvas.drawPath(
          Path()
            ..moveTo(eye.dx - 6.4, eye.dy + 1.2)
            ..quadraticBezierTo(eye.dx, eye.dy + 6.6, eye.dx + 6.4, eye.dy + 1.2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..color = _ink.withValues(alpha: shut),
        );
      }
    }
    canvas.restore();
  }

  void _drawExtras(Canvas canvas) {
    final beat = math.sin(loop * 2 * math.pi);
    switch (state) {
      case MeloState.welcome || MeloState.happy:
        _sparkle(canvas, const Offset(16, 26), 5.5 * (0.8 + 0.2 * beat), tint.crest);
        _sparkle(canvas, const Offset(105, 20), 3.6 * (0.8 - 0.2 * beat), tint.crest.withValues(alpha: 0.85));
      case MeloState.celebrate:
        _sparkle(canvas, const Offset(15, 24), 5.5 * (0.8 + 0.2 * beat), const Color(0xFFFFB534));
        _sparkle(canvas, const Offset(106, 17), 4.2 * (0.8 - 0.2 * beat), const Color(0xFFFFB534));
        const confetti = [
          (Offset(28, 9), Color(0xFF45C4B0), 0.5),
          (Offset(47, 3.5), Color(0xFFFF7E93), -0.4),
          (Offset(74, 4), Color(0xFF6CB6FF), 0.7),
          (Offset(93, 10), Color(0xFFFFB534), -0.6),
          (Offset(8, 44), Color(0xFFFF7E93), 0.2),
          (Offset(113, 40), Color(0xFF45C4B0), -0.3),
        ];
        for (final (i, (at, color, turn)) in confetti.indexed) {
          final drift = math.sin((loop + i / confetti.length) * 2 * math.pi);
          canvas.save();
          canvas.translate(at.dx, at.dy + drift * 1.6);
          canvas.rotate(turn + drift * 0.5);
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 5.4, height: 2.6), const Radius.circular(1.2)),
            Paint()..color = color,
          );
          canvas.restore();
        }
      case MeloState.thinking:
        final white = Paint()..color = Colors.white;
        final edge = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFFD9D3F5);
        for (final (at, r, lift) in const [(Offset(100, 43), 2.4, 0.4), (Offset(106, 35), 3.6, 0.8), (Offset(111, 22), 6.6, 1.4)]) {
          final c = at + Offset(0, -beat * lift);
          canvas.drawCircle(c, r, white);
          canvas.drawCircle(c, r, edge);
        }
      case MeloState.curious || MeloState.error || MeloState.companion:
        break;
    }
  }

  /// A four-pointed twinkle.
  void _sparkle(Canvas canvas, Offset c, double r, Color color) {
    final k = r * 0.28;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + k, c.dy - k)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx + k, c.dy + k)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - k, c.dy + k)
        ..lineTo(c.dx - r, c.dy)
        ..lineTo(c.dx - k, c.dy - k)
        ..close(),
      Paint()..color = color,
    );
  }

  /// A soft spot of light or shade: solid at its heart, gone at its edge.
  void _softOval(Canvas canvas, Rect rect, Color color, double opacity) {
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * 0.35),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.6, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant MeloPainter old) =>
      old.breath != breath ||
      old.blink != blink ||
      old.tailWag != tailWag ||
      old.leftGaze != leftGaze ||
      old.rightGaze != rightGaze ||
      old.state != state ||
      old.tint != tint ||
      old.mouthOpen != mouthOpen ||
      old.tongueFlick != tongueFlick ||
      old.squash != squash ||
      old.lift != lift ||
      old.joy != joy ||
      old.loop != loop;
}
