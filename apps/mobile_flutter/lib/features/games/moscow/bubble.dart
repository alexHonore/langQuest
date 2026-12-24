import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/typography.dart';
import 'city_controls.dart';
import 'dialogue.dart';
import 'neighborhood.dart';

/// The speech pointer uses the same projection as the two 3D renderers.
/// Only the pointer and position change during the camera move.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({
    super.key,
    required this.world,
    required this.person,
    required this.line,
    required this.translated,
    required this.script,
    required this.speaking,
    required this.pending,
    required this.slow,
    required this.progress,
    required this.replay,
    required this.slower,
    this.voiced = true,
  });
  final Neighborhood world;
  final Neighbor person;
  final Phrase line;
  final bool translated, speaking, pending, slow;

  /// How the line is written: the app's choice for the course.
  final ScriptDisplay script;
  final ValueNotifier<double> progress;
  final VoidCallback? replay, slower;
  // Whether this line has a voice. Without one, no listening button is shown.
  final bool voiced;

  Widget _words(String words) {
    const style = TextStyle(fontSize: 19, height: 1.24, color: ink, fontWeight: FontWeight.w700);
    if (!speaking || world.reduced) return Text(words, style: style);
    return ValueListenableBuilder<double>(
      valueListenable: progress,
      builder: (context, p, _) {
        final at = (words.length * p).floor().clamp(0, words.length);
        final start = at == 0 ? 0 : words.lastIndexOf(' ', at - 1) + 1;
        final next = words.indexOf(' ', at);
        final end = next == -1 ? words.length : next;
        return Text.rich(
          TextSpan(
            children: [
              TextSpan(text: words.substring(0, start)),
              TextSpan(
                text: words.substring(start, end),
                style: const TextStyle(color: purple, backgroundColor: Color(0xffebe6ff)),
              ),
              TextSpan(
                text: words.substring(end),
                style: const TextStyle(color: Color(0xff635f77)),
              ),
            ],
          ),
          style: style,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 69;
    final written = cityLine(script, line.ru, line.latin);
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final wide = w > h * 1.12;
        final width = math.min(wide ? w * .46 : w - 30, 364.0);
        final tight = h < 500;
        return AnimatedBuilder(
          animation: world.framing,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 3, 10, 13),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        person.label,
                        overflow: TextOverflow.ellipsis,
                        style: displayStyle(size: 17, color: purple),
                      ),
                    ),
                    if (voiced) ...[
                      IconButton(
                        onPressed: replay,
                        tooltip: 'Réécouter',
                        icon: pending
                            ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, semanticsLabel: 'Préparation de la voix'))
                            : Icon(speaking && !slow ? LucideIcons.audioLines : LucideIcons.volume2, size: 21),
                        style: IconButton.styleFrom(foregroundColor: purple, backgroundColor: speaking && !slow ? const Color(0xffebe6ff) : null),
                      ),
                      Tooltip(
                        message: 'Ralentir',
                        child: TextButton.icon(
                          onPressed: slower,
                          icon: const Icon(LucideIcons.snail, size: 19),
                          label: const Text('Lent'),
                          style: TextButton.styleFrom(foregroundColor: purple, backgroundColor: slow ? const Color(0xffebe6ff) : null),
                        ),
                      ),
                    ] else
                      const SizedBox(height: 40),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    key: ValueKey((line.ru, translated)),
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(liveRegion: true, child: _words(written.lead)),
                        if (written.under case final under? when !tight)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(under, style: const TextStyle(fontSize: 14, color: Color(0xff625e76))),
                          ),
                        if (translated && line.fr.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              line.fr,
                              style: const TextStyle(fontSize: 15, color: Color(0xff483899), fontWeight: FontWeight.w600),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          builder: (context, child) {
            final head = StreetCamera(box.biggest, world).point(world.people[person]!.pos, 1.92);
            final left = wide ? 15.0 : (head.dx - width * .5).clamp(15.0, w - width - 15 + .001);
            final bottom = wide ? top + math.min(210.0, math.max(94.0, (h - top) * .51)) : math.max(top + 100, math.min(head.dy - 18, h * .46));
            final x = (head.dx - left).clamp(30.0, width - 30);
            return Stack(
              children: [
                Positioned(
                  left: left,
                  width: width,
                  top: wide ? top : null,
                  bottom: wide ? null : h - bottom,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: bottom - top),
                    child: CustomPaint(key: const ValueKey('moscow-bubble'), painter: _BubbleShape(x, wide), child: child),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _BubbleShape extends CustomPainter {
  const _BubbleShape(this.x, this.wide);
  final double x;
  final bool wide;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height, r = size.width;
    final body = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(23)));
    final tail = wide
        ? (Path()
            ..moveTo(r - 1, y * .42)
            ..lineTo(r + 15, y * .56)
            ..lineTo(r - 1, y * .66)
            ..close())
        : (Path()
            ..moveTo(x - 14, y - 1)
            ..quadraticBezierTo(x - 9, y + 8, x + 2, y + 16)
            ..quadraticBezierTo(x + 4, y + 8, x + 13, y - 1)
            ..close());
    final path = Path.combine(PathOperation.union, body, tail);
    canvas.drawShadow(path, const Color(0x990e0d28), 8, true);
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_BubbleShape old) => old.x != x || old.wide != wide;
}
