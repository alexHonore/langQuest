import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import 'melo_model.dart';
import 'melo_painter.dart';

/// Melo, the mascot: shown unless the learner turned it off (Settings › Display; it never carries information of its
/// own), and still under reduced motion.
///
/// He is alive to the touch: his eyes follow a finger or the mouse, he squashes under a press, and a tap makes him
/// crouch, hop and grin.
class MeloWidget extends ConsumerWidget {
  final MeloState state;
  final String? courseTrackId;
  final String? speech;
  final double size;
  final VoidCallback? onTap;

  const MeloWidget({super.key, this.state = MeloState.companion, this.courseTrackId, this.speech, this.size = 96.0, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(appStateProvider.select((s) => s.learner.mascot))) return const SizedBox.shrink();
    return _MeloAnimated(state: state, courseTrackId: courseTrackId, speech: speech, size: size, onTap: onTap);
  }
}

class _MeloAnimated extends StatefulWidget {
  final MeloState state;
  final String? courseTrackId;
  final String? speech;
  final double size;
  final VoidCallback? onTap;

  const _MeloAnimated({required this.state, required this.courseTrackId, required this.speech, required this.size, required this.onTap});

  @override
  State<_MeloAnimated> createState() => _MeloAnimatedState();
}

class _MeloAnimatedState extends State<_MeloAnimated> with TickerProviderStateMixin {
  // What never stops: breathing, the tail, and whatever the mood repeats (a waving arm, twinkles, thought bubbles).
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));
  late final _tail = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  // What happens now and then, or under a finger.
  late final _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
  late final _gaze = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  late final _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 130));
  late final _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 720));
  late final _joy = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final _motion = Listenable.merge([_breath, _tail, _loop, _blink, _gaze, _press, _hop, _joy]);

  Timer? _blinkTimer;
  Timer? _wanderTimer;
  Timer? _stillJoyTimer;
  final _random = math.Random();

  // Each eye glides from where it looked to where it looks now.
  var _leftFrom = Offset.zero, _leftTo = Offset.zero;
  var _rightFrom = Offset.zero, _rightTo = Offset.zero;

  /// The eyes are on a finger or the mouse, so they do not wander.
  var _following = false;

  /// Under reduced motion a tap still earns a smile: a change of face, not a movement.
  var _stillJoy = false;

  /// Reduced motion (the device's setting or the learner's): Melo stands still, eyes ahead, mid-breath.
  bool? _still;

  Offset get _left => Offset.lerp(_leftFrom, _leftTo, Curves.easeOutCubic.transform(_gaze.value))!;
  Offset get _right => Offset.lerp(_rightFrom, _rightTo, Curves.easeOutCubic.transform(_gaze.value))!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = context.reduceMotion;
    if (still == _still) return;
    _still = still;
    _blinkTimer?.cancel();
    _wanderTimer?.cancel();
    if (still) {
      for (final c in [_hop, _press, _joy, _blink]) {
        c.value = 0;
      }
      _breath.value = 0.5;
      _tail.value = 0.5;
      _loop.value = 0.25;
      _following = false;
      _lookAt(Offset.zero, Offset.zero, glide: false);
    } else {
      _breath.repeat(reverse: true);
      _tail.repeat(reverse: true);
      _loop.repeat();
      _scheduleNextBlink();
      // A chameleon's eyes move on their own: mostly together, now and then each its own way, often back to you.
      _wanderTimer = Timer.periodic(const Duration(milliseconds: 1700), (_) {
        if (!mounted || _following) return;
        final roll = _random.nextDouble();
        if (roll < 0.35) {
          _lookAt(Offset.zero, Offset.zero);
        } else if (roll < 0.8) {
          final at = _randomGaze();
          _lookAt(at, at);
        } else {
          _lookAt(_randomGaze(), _randomGaze());
        }
      });
    }
  }

  Offset _randomGaze() => Offset((_random.nextDouble() * 2 - 1) * 0.8, (_random.nextDouble() * 2 - 1) * 0.6);

  void _lookAt(Offset left, Offset right, {bool glide = true}) {
    _leftFrom = glide ? _left : left;
    _rightFrom = glide ? _right : right;
    _leftTo = left;
    _rightTo = right;
    if (glide) {
      _gaze.forward(from: 0);
    } else {
      _gaze.value = 1;
      if (mounted) setState(() {});
    }
  }

  void _scheduleNextBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 2500 + _random.nextInt(3500)), () {
      if (!mounted) return;
      _blink.forward().then((_) {
        if (mounted) _blink.reverse();
      });
      _scheduleNextBlink();
    });
  }

  /// Both eyes turn to a point given in this widget's own coordinates.
  void _follow(Offset local) {
    if (_still ?? true) return;
    _following = true;
    final p = local * (120 / widget.size);
    Offset toward(Offset eye) {
      final d = (p - eye) / 30;
      return d.distance > 1 ? d / d.distance : d;
    }

    _lookAt(toward(const Offset(39.5, 50)), toward(const Offset(80.5, 50)), glide: false);
  }

  void _letGo() {
    if (_press.value > 0) _press.reverse();
    if (!_following) return;
    _following = false;
    if (_still == false) _lookAt(Offset.zero, Offset.zero);
  }

  void _handleTap() {
    HapticFeedback.lightImpact();
    if (_still == false) {
      _hop.forward(from: 0);
      _joy.forward(from: 0);
    } else {
      _stillJoyTimer?.cancel();
      setState(() => _stillJoy = true);
      _stillJoyTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) setState(() => _stillJoy = false);
      });
    }
    widget.onTap?.call();
  }

  /// A hop, from crouch to settle: how far off the ground he is, how squashed, and how far his tongue is out.
  ({double lift, double squash, double tongue}) get _hopPose {
    final t = _hop.value;
    if (t <= 0 || t >= 1) return (lift: 0, squash: 0, tongue: 0);
    const crouch = 0.18, land = 0.64;
    if (t < crouch) return (lift: 0, squash: Curves.easeOut.transform(t / crouch) * 0.7, tongue: 0);
    if (t < land) {
      // In the air he stretches; he meets the ground squashed again.
      final arc = math.sin((t - crouch) / (land - crouch) * math.pi);
      return (lift: arc, squash: 0.7 - 1.15 * arc, tongue: arc);
    }
    final settle = (t - land) / (1 - land);
    return (lift: 0, squash: 0.7 * (1 - settle) * (1 - settle) * math.cos(settle * 1.5 * math.pi), tongue: 0);
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _wanderTimer?.cancel();
    _stillJoyTimer?.cancel();
    for (final c in [_breath, _tail, _loop, _blink, _gaze, _press, _hop, _joy]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tint = MeloTint.forCourseAndState(widget.courseTrackId, widget.state);
    final still = _still ?? true;

    // Decorative unless the caller gives Melo something to do: no unnamed "button" for screen readers. A raw pointer
    // listener (not a drag recogniser) lets his eyes follow a finger without taking the scroll from the page.
    final melo = RepaintBoundary(
      child: MouseRegion(
        onHover: (e) => _follow(e.localPosition),
        onExit: (_) => _letGo(),
        child: Listener(
          onPointerDown: (e) {
            if (!still) _press.forward();
            _follow(e.localPosition);
          },
          onPointerMove: (e) => _follow(e.localPosition),
          onPointerUp: (_) => _letGo(),
          onPointerCancel: (_) => _letGo(),
          child: GestureDetector(
            excludeFromSemantics: widget.onTap == null,
            onTap: _handleTap,
            child: AnimatedBuilder(
              animation: _motion,
              builder: (context, _) {
                final hop = _hopPose;
                final joyful = _stillJoy || (_joy.value > 0 && _joy.value < 1);
                return CustomPaint(
                  size: Size.square(widget.size),
                  painter: MeloPainter(
                    state: widget.state,
                    tint: tint,
                    breath: _breath.value,
                    blink: _blink.value,
                    tailWag: _tail.value * 2 - 1,
                    leftGaze: _left,
                    rightGaze: _right,
                    tongueFlick: hop.tongue,
                    squash: (hop.squash + _press.value * 0.5).clamp(-0.6, 1.0),
                    lift: hop.lift,
                    joy: joyful ? 1 : 0,
                    loop: _loop.value,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    final speech = widget.speech;
    if (speech == null || speech.isEmpty) return melo;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        melo,
        const SizedBox(width: 12),
        Expanded(
          child: GlassContainer(
            level: GlassLevel.level2,
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            customGlow: tint.crest.withValues(alpha: 0.35),
            child: Text(
              speech,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: LangQuestColors.of(context).textPrimary, height: 1.35),
            ),
          ),
        ),
      ],
    );
  }
}
