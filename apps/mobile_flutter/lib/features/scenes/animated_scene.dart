import 'package:flutter/material.dart';

import '../../core/layout/motion.dart';
import 'diorama_kit.dart';
import 'scene_models.dart';
import 'scene_painter.dart';

/// A place as a little diorama, behind whatever [child] stands in it.
///
/// It lives on its own (steam, lamps, clouds, a clock) and answers the learner: a tap makes what stands near the
/// finger hop and the lamps flare; a drag, or the mouse passing over, shows the stage a little from the side.
/// Under reduced motion, and as a thumbnail ([animate] off), it is a still picture.
class AnimatedSceneWidget extends StatefulWidget {
  final SceneId sceneId;

  /// Day or evening to start with; null follows the theme (daylight in the light theme, evening in the dark one).
  final SceneVariant? initialVariant;
  final double height;
  final double? width;
  final Widget? child;
  final bool showTimeToggle;

  /// Localized scene name for the corner badge (defaults to the English scene title).
  final String? title;

  /// The corner badge with the scene's name (off for a thumbnail).
  final bool showTitle;

  /// A small control right after the scene's name (the place's sound button).
  final Widget? titleAction;

  /// The scene's slow loop of life, and its answers to a touch. Off for a thumbnail: a still picture.
  final bool animate;
  final double radius;

  const AnimatedSceneWidget({
    super.key,
    required this.sceneId,
    this.title,
    this.initialVariant,
    this.height = 200,
    this.width,
    this.child,
    this.showTimeToggle = true,
    this.showTitle = true,
    this.titleAction,
    this.animate = true,
    this.radius = 20,
  });

  @override
  State<AnimatedSceneWidget> createState() => _AnimatedSceneWidgetState();
}

class _AnimatedSceneWidgetState extends State<AnimatedSceneWidget> with TickerProviderStateMixin {
  /// A still scene is drawn a little into its loop, where its lights are on and its steam is rising.
  static const _stillAt = 0.3;

  late final _ambient = AnimationController(vsync: this, duration: Stage.loop, value: _stillAt);
  late final _poke = AnimationController(vsync: this, duration: const Duration(milliseconds: 950), value: 1);
  late final _lean = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final _motion = Listenable.merge([_ambient, _poke, _lean]);

  SceneVariant? _variant;
  bool _live = false;

  Offset? _pokeAt;
  Offset? _downAt;
  var _moved = false;
  // The stage leans toward a finger or the mouse, and comes back when they leave.
  var _leanFrom = Offset.zero, _leanTo = Offset.zero;

  Offset get _parallax => Offset.lerp(_leanFrom, _leanTo, Curves.easeOutCubic.transform(_lean.value))!;

  @override
  void initState() {
    super.initState();
    _variant = widget.initialVariant;
  }

  /// The scene's own life runs unless reduced motion is on.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _variant ??= Theme.of(context).brightness == Brightness.dark ? SceneVariant.evening : SceneVariant.day;
    final live = widget.animate && !context.reduceMotion;
    if (live == _live) return;
    _live = live;
    if (live) {
      _ambient.repeat();
    } else {
      _ambient.value = _stillAt;
      _poke.value = 1;
      _leanFrom = _leanTo = Offset.zero;
      _lean.value = 1;
    }
  }

  @override
  void dispose() {
    _ambient.dispose();
    _poke.dispose();
    _lean.dispose();
    super.dispose();
  }

  void _leanTowards(Offset to, {bool glide = false}) {
    _leanFrom = glide ? _parallax : to;
    _leanTo = to;
    if (glide) {
      _lean.forward(from: 0);
    } else {
      _lean.value = 1;
      setState(() {});
    }
  }

  /// Where a pointer is, as a lean: −1 at the left and top edges, 1 at the right and bottom.
  Offset _leanAt(Offset local, Size size) => Offset((local.dx / size.width * 2 - 1).clamp(-1.0, 1.0), (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final sceneDef = SceneDefinition.get(widget.sceneId);
    final variant = _variant ?? SceneVariant.evening;
    final evening = variant == SceneVariant.evening;

    final Widget painted = AnimatedBuilder(
      animation: _motion,
      builder: (context, _) => CustomPaint(
        painter: ScenePainter(
          sceneId: widget.sceneId,
          variant: variant,
          animationProgress: _ambient.value,
          parallaxOffset: _parallax,
          poke: _poke.value,
          pokeAt: _pokeAt,
        ),
      ),
    );
    var picture = painted;
    if (_live) {
      // Raw pointers, not a drag recogniser: the page keeps its scroll, and what stands in the scene keeps its taps.
      picture = LayoutBuilder(
        builder: (context, box) => MouseRegion(
          onHover: (e) => _leanTowards(_leanAt(e.localPosition, box.biggest) * 0.6),
          onExit: (_) => _leanTowards(Offset.zero, glide: true),
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              _downAt = e.localPosition;
              _moved = false;
            },
            onPointerMove: (e) {
              final from = _downAt;
              if (from == null) return;
              final drag = e.localPosition - from;
              if (drag.distance > 10) _moved = true;
              if (!_moved) return;
              _leanTowards(Offset((drag.dx / (box.maxWidth * 0.4)).clamp(-1.0, 1.0), (drag.dy / (box.maxHeight * 0.6)).clamp(-1.0, 1.0)));
            },
            onPointerUp: (e) {
              if (!_moved && _downAt != null) {
                _pokeAt = e.localPosition;
                _poke.forward(from: 0);
              }
              _downAt = null;
              if (_moved) _leanTowards(Offset.zero, glide: true);
            },
            onPointerCancel: (_) {
              _downAt = null;
              _leanTowards(Offset.zero, glide: true);
            },
            child: painted,
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        height: widget.height,
        width: widget.width ?? double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: picture),

            // The scene's name, and what goes with it. The action's finger-sized target is centred on the name's line.
            if (widget.showTitle)
              Positioned(
                top: widget.titleAction == null ? 10 : 0,
                left: 12,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: evening ? const Color(0xCC19172A) : const Color(0xE6FFFFFF),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: evening ? null : const [BoxShadow(color: Color(0x1F1B1640), blurRadius: 8, offset: Offset(0, 2))],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            evening ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded,
                            size: 13,
                            color: evening ? const Color(0xFFFFB547) : const Color(0xFFE39A00),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            widget.title ?? sceneDef.title,
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: evening ? Colors.white : const Color(0xFF2E2A4A)),
                          ),
                        ],
                      ),
                    ),
                    ?widget.titleAction,
                  ],
                ),
              ),

            // Day or evening.
            if (widget.showTimeToggle)
              Positioned(
                top: 12,
                right: 14,
                child: GestureDetector(
                  onTap: () => setState(() => _variant = evening ? SceneVariant.day : SceneVariant.evening),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xB30B0913),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0x33FFFFFF)),
                    ),
                    child: Icon(evening ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined, size: 14, color: Colors.white),
                  ),
                ),
              ),

            // Who and what stands in the scene.
            if (widget.child != null) widget.child!,
          ],
        ),
      ),
    );
  }
}
