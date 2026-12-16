import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/typography.dart';

/// A static portrait keeps the 3D renderer off the Play tab.
class MoscowGameCard extends StatelessWidget {
  const MoscowGameCard({super.key});

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 750;
    const title = 'Balade à Moscou';
    const pitch = 'Parlez russe en ville';
    void open() => context.push('/play/moscow');
    return Semantics(
      button: true,
      label: '$title. $pitch',
      onTap: open,
      excludeSemantics: true,
      child: Material(
        borderRadius: BorderRadius.circular(23),
        clipBehavior: Clip.antiAlias,
        color: const Color(0xff513bcc),
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [Color(0xff4024ad), Color(0xff6243d7), Color(0xff9972f4), Color(0xfff491ac)],
              stops: [0, .42, .78, 1],
            ),
          ),
          child: InkWell(
            onTap: open,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                const Positioned.fill(child: CustomPaint(painter: _Skyline())),
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: FractionallySizedBox(
                      widthFactor: .475,
                      heightFactor: .98,
                      child: Image.asset('assets/games/moscow.webp', fit: BoxFit.contain, alignment: Alignment.bottomRight),
                    ),
                  ),
                ),
                LayoutBuilder(
                  builder: (context, box) {
                    final inset = compact ? 14.0 : 18.0;
                    return Container(
                      width: box.maxWidth * .56,
                      constraints: BoxConstraints(minHeight: compact ? 100 : 138),
                      padding: EdgeInsets.fromLTRB(inset, compact ? 10 : 16, 0, compact ? 10 : 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: displayStyle(size: (box.maxWidth * .059).clamp(17, 25), color: Colors.white),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            pitch,
                            style: TextStyle(fontSize: compact ? 12.5 : 14, fontWeight: FontWeight.w500, color: const Color(0xfff6efff)),
                          ),
                          SizedBox(height: compact ? 9 : 15),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: const [BoxShadow(color: Color(0x400f0040), offset: Offset(0, 3), blurRadius: 5)],
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 15, vertical: compact ? 6 : 9),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(LucideIcons.play, color: Color(0xff5530bd), size: 15),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Explorer',
                                      style: displayStyle(size: compact ? 14 : 16, color: const Color(0xff4923a4)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Skyline extends CustomPainter {
  const _Skyline();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawCircle(Offset(w * .785, h * .80), w * .243, Paint()..color = const Color(0x43ffe0a5));
    // Onion domes and spires in the distance.
    void tower(double x, double y, double r, Color color) {
      final p = Paint()..color = color;
      final path = Path()
        ..moveTo(x - r * .69, h)
        ..lineTo(x - r * .69, y + r * .8)
        ..cubicTo(x - r * 1.65, y - r * .26, x - r * .26, y - r * .45, x, y - r * 1.48)
        ..cubicTo(x + r * .26, y - r * .45, x + r * 1.65, y - r * .26, x + r * .69, y + r * .8)
        ..lineTo(x + r * .69, h)
        ..close();
      canvas.drawPath(path, p);
      canvas.drawLine(Offset(x, y - r * 1.45), Offset(x, y - r * 1.92), p..strokeWidth = 1.6);
      canvas.drawCircle(Offset(x, y - r * 1.92), 2, p);
    }

    tower(w * .495, h * .84, w * .043, const Color(0x462b198f));
    tower(w * .58, h * .49, w * .038, const Color(0x503e249a));
    tower(w * .985, h * .41, w * .049, const Color(0x40401e91));
    for (final (x, y, r) in const [(.46, .12, 3.5), (.53, .39, 2.7), (.64, .12, 5.0), (.92, .16, 3.4), (.405, .79, 4.5)]) {
      final star = Path()..moveTo(0, -r * 1.4);
      for (final (dx, dy) in [(r, 0.0), (0.0, r * 1.4), (-r, 0.0), (0.0, -r * 1.4)]) {
        star.quadraticBezierTo(0, 0, dx, dy);
      }
      canvas.drawPath(star.shift(Offset(x * w, y * h)), Paint()..color = const Color(0xffffe7a0));
    }
  }

  @override
  bool shouldRepaint(_Skyline oldDelegate) => false;
}
