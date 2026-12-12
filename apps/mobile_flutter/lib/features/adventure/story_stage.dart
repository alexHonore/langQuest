import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/layout/motion.dart';
import '../../l10n/l10n.dart';
import '../characters/clay_face.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../scenes/animated_scene.dart';
import '../scenes/scene_models.dart';
import 'drink.dart';
import 'story_widgets.dart';

/// A continuous shot. Changing the line does not remount the actor or the set.
class StoryStage extends StatefulWidget {
  const StoryStage({
    super.key,
    required this.plan,
    required this.height,
    this.speaking = false,
    this.cue,
    this.night = false,
    this.greet = true,
    this.prop,
    this.location,
    this.radius = 24,
  });

  final MissionLearnPlan plan;
  final double height, radius;
  final bool speaking, night, greet;
  final ClayCue? cue;
  final String? location;
  final Widget? prop;

  @override
  State<StoryStage> createState() => _StoryStageState();
}

class _StoryStageState extends State<StoryStage> {
  bool _entered = false;
  bool _wave = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _entered = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scene = sceneIdForMission(widget.plan.mission);
    final look = widget.plan.characterLook;
    final h = widget.height;
    final dark = widget.night;
    final still = context.reduceMotion;
    final table = scene == SceneId.cafe || scene == SceneId.restaurant || scene == SceneId.market;
    final prop =
        widget.prop ??
        switch (scene) {
          SceneId.cafe || SceneId.restaurant => const Drink(large: false, iced: false, milk: true, sugar: false),
          SceneId.market => MarketFruit(track: widget.plan.track.id),
          _ => null,
        };
    final up = still || _entered;
    final cue = widget.cue ?? (widget.greet && _wave && !still ? const ClayCue(ClayReaction.wave, -1) : null);
    return AnimatedSceneWidget(
      sceneId: scene,
      height: h,
      showTitle: false,
      showTimeToggle: false,
      radius: widget.radius,
      initialVariant: SceneVariant.day,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (dark) const ColoredBox(color: Color(0x57312a45)),
          if (look != null)
            AnimatedSlide(
              offset: Offset(0, up ? 0 : .27),
              // Let the entrance land before the greeting starts.
              onEnd: () {
                if (mounted && widget.greet && !_wave && !still) setState(() => _wave = true);
              },
              curve: Curves.easeOutBack,
              duration: still ? Duration.zero : const Duration(milliseconds: 600),
              child: Align(
                alignment: Alignment(0, table ? .96 : .85),
                child: AnimatedScale(
                  alignment: Alignment.bottomCenter,
                  scale: widget.speaking && !still ? 1.065 : 1,
                  duration: still ? Duration.zero : const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0x33231029), blurRadius: 18, offset: Offset(0, 5))],
                    ),
                    child: ClayFace(look: look, size: h * .82, speaking: widget.speaking, cue: cue),
                  ),
                ),
              ),
            ),
          if (table) const IgnorePointer(child: CustomPaint(painter: _Counter())),
          if (prop != null)
            Positioned(
              right: h * .10,
              bottom: h * .005,
              child: IgnorePointer(
                child: AnimatedSwitcher(
                  duration: still ? Duration.zero : const Duration(milliseconds: 460),
                  transitionBuilder: (child, animation) => SlideTransition(
                    position: Tween(begin: const Offset(1.5, 0), end: Offset.zero).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack)),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: SizedBox.square(
                    key: ValueKey((prop.key, up)),
                    dimension: up ? h * .395 : 0,
                    child: FittedBox(child: prop),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 11,
            top: 11,
            child: DecoratedBox(
              decoration: BoxDecoration(color: dark ? const Color(0xd02b253d) : const Color(0xeefefeff), borderRadius: BorderRadius.circular(35)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.mapPin, size: 13, color: dark ? Colors.white : const Color(0xff262240)),
                    const SizedBox(width: 5),
                    Text(
                      widget.location ?? sceneCity(context.l10n, widget.plan.track.id, widget.plan.mission.blueprintKey) ?? sceneTitle(context.l10n, scene),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: dark ? Colors.white : const Color(0xff262240)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Counter extends CustomPainter {
  const _Counter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawOval(Rect.fromLTRB(-.09 * w, .9 * h, 1.09 * w, h * 1.23), Paint()..color = const Color(0xffb56b46));
    canvas.drawOval(
      Rect.fromLTRB(-.05 * w, .9 * h, w * 1.05, h * 1.08),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xffffe4ba), Color(0xffefaa71)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, h * .89, w, h * .1)),
    );
  }

  @override
  bool shouldRepaint(_Counter oldDelegate) => false;
}

class MarketFruit extends StatelessWidget {
  const MarketFruit({super.key, required this.track});
  final String track;
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(108), painter: _FruitPainter(track));
}

class _FruitPainter extends CustomPainter {
  const _FruitPainter(this.track);
  final String track;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawOval(
      const Rect.fromLTWH(2, 79, 106, 22),
      Paint()
        ..color = const Color(0x492f1e14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    for (final p in const [Offset(51, 39), Offset(28, 71), Offset(79, 72)]) {
      final berry = track == 'spanish-latin-american';
      final palette = switch (track) {
        'russian' || 'arabic-moroccan' || 'chinese-simplified' || 'spanish-latin-american' => const [Color(0xffffaa7e), Color(0xffed4744), Color(0xffad1b30)],
        'spanish-spain' => const [Color(0xffeef682), Color(0xffb7ce61), Color(0xff659346)],
        'lingala' => const [Color(0xffffe679), Color(0xffffb035), Color(0xffba5729)],
        _ => const [Color(0xffffd766), Color(0xffff991f), Color(0xffce5217)],
      };
      final paint = Paint()..shader = RadialGradient(center: const Alignment(-.38, -.44), radius: .85, colors: palette).createShader(Rect.fromCircle(center: p, radius: 26));
      if (berry) {
        canvas.drawPath(
          Path()
            ..moveTo(p.dx, p.dy + 26)
            ..relativeCubicTo(-14, -6, -47, -60, 0, -48)
            ..relativeCubicTo(47, -12, 14, 42, 0, 48),
          paint,
        );
        for (final seed in const [Offset(-10, -5), Offset(3, -10), Offset(12, 0), Offset(0, 6), Offset(-6, 12)]) {
          canvas.drawOval(Rect.fromCenter(center: p + seed, width: 3, height: 5), Paint()..color = const Color(0xffffce7e));
        }
      } else {
        canvas.drawCircle(p, 26, paint);
      }
      canvas.save();
      canvas.translate(p.dx, p.dy - 23);
      canvas.rotate(-math.pi * .3);
      canvas.drawOval(const Rect.fromLTWH(-4, -5, 23, 11), Paint()..color = const Color(0xff367755));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FruitPainter oldDelegate) => oldDelegate.track != track;
}
