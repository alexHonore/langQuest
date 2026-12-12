import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/layout/motion.dart';
import 'clay_look.dart';
import 'clay_painter.dart';

/// A character's face, alive: it breathes, blinks and looks around, its eyes follow a finger or the mouse, its mouth
/// moves while the character speaks, and a tap gets an answer (a wave and a grin, a wink, a look of surprise).
///
/// Under reduced motion it is a still portrait: a tap or a spoken line changes the face, and nothing moves.
/// Decorative: whoever shows it says who it is.
/// How a character takes what the learner just said.
enum ClayReaction {
  wave,
  surprise,

  /// Understood, or the right reply: a nod and a smile.
  pleased,

  /// Did not catch it, or not the reply that fits: a puzzled look.
  puzzled;

  ClayPose get pose => switch (this) {
    wave => ClayPose.grin,
    surprise => ClayPose.surprised,
    pleased => ClayPose.pleased,
    puzzled => ClayPose.puzzled,
  };
}

/// A reaction for a face to play once: a new [id] plays it again.
@immutable
class ClayCue {
  const ClayCue(this.reaction, this.id);

  final ClayReaction reaction;
  final int id;

  @override
  bool operator ==(Object other) => other is ClayCue && other.reaction == reaction && other.id == id;

  @override
  int get hashCode => Object.hash(reaction, id);
}

class ClayFace extends StatefulWidget {
  const ClayFace({super.key, required this.look, required this.size, this.speaking = false, this.idle = true, this.cue});

  final ClayLook look;
  final double size;

  /// The character is speaking: the mouth moves.
  final bool speaking;

  /// Breathes and sways when left alone. Off for a face among many (a list): it still blinks and answers a touch.
  final bool idle;

  /// A reaction to play (each new cue once): how the character takes the learner's reply.
  final ClayCue? cue;

  /// At or under this size a face is drawn with flat values and dot eyes: gradients and lashes do not read there.
  static const flatUnder = 40.0;

  @override
  State<ClayFace> createState() => _ClayFaceState();
}

class _ClayFaceState extends State<ClayFace> with TickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  late final _talk = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  late final _voice = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
  late final _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 150));
  late final _gaze = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  late final _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 130));
  late final _react = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _motion = Listenable.merge([_breath, _talk, _voice, _blink, _gaze, _press, _react]);

  Timer? _blinkTimer;
  Timer? _wanderTimer;
  Timer? _stillTimer;
  final _random = math.Random();

  var _gazeFrom = Offset.zero, _gazeTo = Offset.zero;
  var _following = false;

  /// Which answer the next tap gets, in turn.
  var _reaction = 0;

  /// Under reduced motion a tap changes the face for a moment.
  var _stillReaction = false;

  /// The pose of the reaction playing: a tap's, or the one [ClayFace.cue] asked for.
  ClayPose _reactingPose = _reactions.first;
  bool? _still;

  static const _reactions = [ClayPose.grin, ClayPose.winking, ClayPose.surprised];

  Offset get _look => Offset.lerp(_gazeFrom, _gazeTo, Curves.easeOutCubic.transform(_gaze.value))!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = context.reduceMotion;
    if (still == _still) return;
    _still = still;
    _blinkTimer?.cancel();
    _wanderTimer?.cancel();
    if (still) {
      for (final c in [_breath, _talk, _voice, _blink, _press, _react]) {
        c.stop();
        c.value = 0;
      }
      _following = false;
      _lookAt(Offset.zero, glide: false);
    } else {
      _startIdle();
      _syncVoice();
      _scheduleNextBlink();
      _wanderTimer = Timer.periodic(const Duration(milliseconds: 2300), (_) {
        if (!mounted || _following) return;
        _lookAt(_random.nextDouble() < 0.45 ? Offset.zero : Offset((_random.nextDouble() * 2 - 1) * 1.3, (_random.nextDouble() * 2 - 1) * 0.7));
      });
    }
  }

  @override
  void didUpdateWidget(ClayFace old) {
    super.didUpdateWidget(old);
    if (widget.cue case final cue? when cue != old.cue) _playReaction(cue.reaction.pose);
    if (_still != false) return;
    if (old.idle != widget.idle) _startIdle();
    if (old.speaking != widget.speaking) _syncVoice();
  }

  void _startIdle() {
    if (widget.idle) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else {
      _breath.stop();
      _breath.value = 0;
    }
  }

  void _syncVoice() {
    if (widget.speaking) {
      _voice.forward();
      if (!_talk.isAnimating) _talk.repeat();
    } else {
      _voice.reverse().whenCompleteOrCancel(() {
        if (mounted && !widget.speaking) _talk.stop();
      });
    }
  }

  void _lookAt(Offset to, {bool glide = true}) {
    _gazeFrom = glide ? _look : to;
    _gazeTo = to;
    if (glide) {
      _gaze.forward(from: 0);
    } else {
      _gaze.value = 1;
      if (mounted) setState(() {});
    }
  }

  void _scheduleNextBlink() {
    _blinkTimer = Timer(Duration(milliseconds: 2400 + _random.nextInt(3600)), () {
      if (!mounted) return;
      _blink.forward().then((_) {
        if (mounted) _blink.reverse();
      });
      _scheduleNextBlink();
    });
  }

  /// The eyes turn to a point given in this widget's own coordinates.
  void _follow(Offset local) {
    if (_still ?? true) return;
    _following = true;
    final p = (local - Offset(widget.size / 2, widget.size / 2)) * (112 / widget.size) + const Offset(60, 60);
    final d = (p - const Offset(60, 53)) / 26;
    final toward = d.distance > 1 ? d / d.distance : d;
    _lookAt(Offset(toward.dx * 1.7, toward.dy * 1.2), glide: false);
  }

  void _letGo() {
    if (_press.value > 0) _press.reverse();
    if (!_following) return;
    _following = false;
    if (_still == false) _lookAt(Offset.zero);
  }

  void _handleTap() {
    HapticFeedback.selectionClick();
    if (_still == false && _react.isAnimating) _reaction = (_reaction + 1) % _reactions.length;
    _playReaction(_reactions[_reaction], then: () => _reaction = (_reaction + 1) % _reactions.length);
  }

  /// Plays [pose] once: in, held, out; under reduced motion, the face changes for a moment.
  void _playReaction(ClayPose pose, {VoidCallback? then}) {
    _reactingPose = pose;
    if (_still == false) {
      _react.forward(from: 0).whenComplete(() {
        if (mounted) then?.call();
      });
    } else {
      _stillTimer?.cancel();
      setState(() => _stillReaction = true);
      _stillTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) {
          setState(() {
            _stillReaction = false;
            then?.call();
          });
        }
      });
    }
  }

  /// The mouth of someone talking: syllables, with a breath between words.
  double get _syllable {
    final t = _talk.value * 2 * math.pi;
    final beat = 0.5 + 0.5 * math.sin(t * 6);
    final phrase = 0.55 + 0.45 * math.sin(t * 2 + 1.3);
    return (beat * phrase).clamp(0.0, 1.0);
  }

  ClayPose get _pose {
    if (_still ?? true) {
      if (_stillReaction) return _reactingPose;
      return widget.speaking ? const ClayPose(smile: 0.3, open: 0.4, browLeft: 0.8, browRight: 0.8) : ClayPose.neutral;
    }
    final breath = Curves.easeInOut.transform(_breath.value);
    final voice = _voice.value;
    var pose = ClayPose(
      tilt: widget.idle ? (breath - 0.5) * 2.2 : 0,
      eyeOpen: 1 - _blink.value,
      gaze: _look,
      smile: 0.5 - 0.2 * voice,
      open: voice * (0.12 + 0.68 * _syllable),
      browLeft: 0.7 * voice,
      browRight: 0.7 * voice,
      lift: breath * 0.9 + voice * 0.4 * _syllable,
      squash: _press.value,
    );
    final t = _react.value;
    if (t > 0 && t < 1) {
      // In quickly, held, then out.
      final amount = t < 0.14 ? Curves.easeOutBack.transform(t / 0.14) : (t > 0.8 ? 1 - Curves.easeIn.transform((t - 0.8) / 0.2) : 1.0);
      final target = _reactingPose.copyWith(
        gaze: _look,
        open: widget.cue?.reaction == ClayReaction.wave && widget.speaking ? pose.open : null,
        waveSwing: math.sin(t * math.pi * 7) * 13,
        lift: pose.lift + math.sin((t / 0.3).clamp(0.0, 1.0) * math.pi) * 3,
        squash: pose.squash,
      );
      pose = ClayPose.lerp(pose, target, amount.clamp(0.0, 1.15));
    }
    return pose;
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _wanderTimer?.cancel();
    _stillTimer?.cancel();
    for (final c in [_breath, _talk, _voice, _blink, _gaze, _press, _react]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = _still ?? true;
    final rig = ClayRig.of(widget.look, dark: Theme.of(context).brightness == Brightness.dark, flat: widget.size < ClayFace.flatUnder);
    // A raw pointer listener (not a drag recogniser): the eyes follow a finger without taking the scroll from the page.
    return ExcludeSemantics(
      child: RepaintBoundary(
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
              excludeFromSemantics: true,
              onTap: _handleTap,
              child: AnimatedBuilder(
                animation: _motion,
                builder: (context, _) => CustomPaint(
                  size: Size.square(widget.size),
                  painter: ClayPainter(rig: rig, pose: _pose),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
