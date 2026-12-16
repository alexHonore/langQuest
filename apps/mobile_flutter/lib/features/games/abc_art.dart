import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'abc_words.dart';

const _paints = [
  Color(0xffe33443),
  Color(0xff2279ed),
  Color(0xffffd118),
  Color(0xff19ad60),
  Color(0xfffc841d),
  Color(0xff9548dd),
  Color(0xff232334),
  Colors.white,
];

extension AbcPalette on AbcTopic {
  Color get tint => const [Color(0xff6554e8), Color(0xffeb6c34), Color(0xffdc4582), Color(0xff078e87)][index];
}

class _Block extends StatelessWidget {
  const _Block(this.child, this.color, {this.angle = 0});
  final Widget child;
  final Color color;
  final double angle;
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x26ffffff), width: 1.5),
        boxShadow: [
          BoxShadow(color: Color.lerp(color, Colors.black, .17)!, offset: const Offset(0, 3)),
          const BoxShadow(color: Color(0x16000000), blurRadius: 6, offset: Offset(0, 5)),
        ],
      ),
      child: child,
    ),
  );
}

Widget _letter(String letter) => Text(
  letter,
  textScaler: TextScaler.noScaling,
  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26),
);

/// Small illustrations for the theme picker. Text in the artwork is decorative.
class AbcArt extends StatelessWidget {
  const AbcArt(this.topic, {super.key});
  final AbcTopic? topic;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 120,
        height: 68,
        child: Stack(
          alignment: Alignment.center,
          children: switch (topic) {
            null || AbcTopic.numbers => [
              Positioned(left: 4, top: 14, child: _Block(_letter(topic == null ? 'A' : '1'), const Color(0xff8b6bfa), angle: -.18)),
              Positioned(right: 4, top: 14, child: _Block(_letter(topic == null ? 'C' : '3'), const Color(0xff06b598), angle: .18)),
              Positioned(top: 4, child: _Block(_letter(topic == null ? 'B' : '2'), const Color(0xffff9b33), angle: .04)),
            ],
            AbcTopic.days => [
              Positioned(top: 14, left: 23, child: Transform.rotate(angle: -.24, child: _Block(_letter('6'), const Color(0xffffaf43)))),
              Positioned(
                top: 6,
                left: 50,
                child: Transform.rotate(angle: .11, child: const _Block(Icon(LucideIcons.calendarDays, color: Colors.white, size: 30), Color(0xffff7050))),
              ),
            ],
            AbcTopic.colors => [
              for (final (i, color) in const [Color(0xff587afb), Color(0xffffc526), Color(0xfffb5e86)].indexed)
                Positioned(left: 9.0 + i * 26, top: i == 1 ? 3 : 14, child: _swatch(color, 48)),
            ],
            AbcTopic.directions => [
              const Positioned(left: 9, top: 8, child: _Block(Icon(LucideIcons.arrowLeft, color: Colors.white, size: 32), Color(0xff1eafa1), angle: -.12)),
              const Positioned(right: 9, top: 8, child: _Block(Icon(LucideIcons.arrowRight, color: Colors.white, size: 32), Color(0xff4a92ee), angle: .12)),
            ],
          },
        ),
      ),
    ),
  );
}

Widget _swatch(Color color, double size) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    color: color,
    shape: BoxShape.circle,
    border: Border.all(color: const Color(0x22000000)),
    boxShadow: [BoxShadow(color: Color.lerp(color, Colors.black, .15)!, offset: const Offset(0, 2))],
  ),
  alignment: const Alignment(-.45, -.46),
  child: Container(
    width: size * .2,
    height: size * .13,
    decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(20)),
  ),
);

/// Color swatches are always accompanied by the color name in the source
/// language. Direction arrows don't mirror with the target script.
class AbcPicture extends StatelessWidget {
  const AbcPicture(this.topic, this.word, {super.key, this.size = 46});
  final AbcTopic topic;
  final int word;
  final double size;
  @override
  Widget build(BuildContext context) {
    final tint = topic.tint;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: FittedBox(
          child: SizedBox.square(
            dimension: 70,
            child: Center(
              child: switch (topic) {
                AbcTopic.colors => _swatch(_paints[word], 60),
                AbcTopic.numbers => _Block(_letter('$word'), tint, angle: -.07),
                AbcTopic.directions => _Block(
                  Icon(
                    const [LucideIcons.arrowLeft, LucideIcons.arrowRight, LucideIcons.arrowUp, LucideIcons.arrowDown][word],
                    size: 34,
                    color: Colors.white,
                    textDirection: TextDirection.ltr,
                  ),
                  tint,
                ),
                AbcTopic.days => Container(
                  width: 62,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tint, width: 2),
                  ),
                  child: Column(
                    children: [
                      Container(
                        height: 12,
                        decoration: BoxDecoration(
                          color: tint,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
                        ),
                      ),
                      Text(
                        '${word + 1}',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(color: tint, fontSize: 26, fontWeight: FontWeight.w900, height: 1.3),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (int i = 0; i < 7; i++)
                            Container(
                              margin: const EdgeInsets.all(1),
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: word == i ? tint : const Color(0xffdfddec)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Match the enamel blocks used by the other topic illustrations.
class AccentArt extends StatelessWidget {
  const AccentArt({super.key});
  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox(
      width: 120,
      height: 68,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final h in [12.0, 30.0, 21.0]) _bar(h),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: _Block(Icon(LucideIcons.mic, color: Colors.white, size: 32), Color(0xff287eec), angle: .14),
          ),
          for (final h in [21.0, 30.0, 12.0]) _bar(h),
        ],
      ),
    ),
  );
  Widget _bar(double height) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 2),
    height: height,
    width: 5,
    decoration: BoxDecoration(color: height == 30 ? const Color(0xff7954ec) : const Color(0xff13bcb0), borderRadius: BorderRadius.circular(4)),
  );
}
