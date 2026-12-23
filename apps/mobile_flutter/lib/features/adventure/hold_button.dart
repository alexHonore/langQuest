import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/layout/motion.dart';
import '../../core/platform/click_origin.dart';
import '../../l10n/l10n.dart';

/// A tap gets the hold hint. System interruptions must explain why the
/// recording disappeared, even when the page was hidden during the hold.
enum HoldCancellation { tap, interrupted }

/// A single pointer owns the microphone. Capture starts on down (important for
/// browser permissions). Only a deliberate release submits the recording.
class HoldButton extends StatefulWidget {
  /// A deliberate hold is measured from contact, including device startup.
  /// The usable audio may be shorter, particularly for a one-word answer.
  static const minHold = Duration(milliseconds: 450);

  const HoldButton({
    super.key,
    required this.active,
    required this.start,
    required this.release,
    required this.cancel,
    this.opening = false,
    this.finishing = false,
    this.elapsed = '',
    this.enabled = true,
    this.level = 0,
    this.compact = false,
    this.local = false,
    this.showLabel = true,
    this.quiet = false,
    this.face,
  });
  final bool active, opening, finishing, enabled, compact, showLabel, local;

  /// Its name is set small: other controls stand beside it, each with a word under it.
  final bool quiet;

  /// A control standing beside the button is a disc this wide, with its name under it.
  static const beside = 52.0;

  /// The diameter of the round button on this screen.
  static double sizeOf(BuildContext context, {bool compact = false}) => compact
      ? 60
      : MediaQuery.sizeOf(context).height < 690
      ? 64
      : 82;

  /// The room the round button takes with its rings: a control beside it lines up with the middle of that.
  static double roomOf(BuildContext context, {bool compact = false}) => sizeOf(context, compact: compact) + (compact ? 16 : 32);
  final double level;
  final VoidCallback start, release;
  final ValueChanged<HoldCancellation> cancel;
  final String elapsed;
  final Widget? face;
  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with WidgetsBindingObserver {
  final _click = ClickOrigin();
  final _anchor = LayerLink();
  final _tip = OverlayPortalController();
  Timer? _tapWindow, _dismiss;
  Duration _pressedAt = Duration.zero;
  int? _pointer;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _tapWindow?.cancel();
    _dismiss?.cancel();
    _click.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) _cancel();
  }

  void _cancel() {
    final held = _pointer != null;
    _pointer = null;
    _tapWindow?.cancel();
    _hideTip();
    if (mounted && (held || widget.active || widget.opening)) widget.cancel(HoldCancellation.interrupted);
  }

  void _begin(int pointer, Duration timeStamp) {
    if (!widget.enabled || widget.active || widget.opening || _pointer != null) return;
    _hideTip();
    _pointer = pointer;
    // Capture from the first syllable. Only decide on release whether the
    // user meant to hold. A quick tap never creates a review or sends audio.
    _pressedAt = timeStamp;
    if (pointer >= 0) HapticFeedback.selectionClick();
    // Some keyboard and synthetic pointer events lack hardware timestamps.
    _tapWindow = Timer(HoldButton.minHold, () => _tapWindow = null);
    widget.start();
  }

  void _end(int pointer, Duration timeStamp) {
    if (_pointer != pointer) return;
    _pointer = null;
    final elapsed = timeStamp - _pressedAt;
    final tapped = elapsed > Duration.zero ? elapsed < HoldButton.minHold : _tapWindow != null;
    _tapWindow?.cancel();
    _tapWindow = null;
    if (tapped) {
      widget.cancel(HoldCancellation.tap);
      _showTip();
      return;
    }
    widget.release();
  }

  void _showTip() {
    _dismiss?.cancel();
    HapticFeedback.selectionClick();
    _tip.show();
    _dismiss = Timer(const Duration(seconds: 3), _hideTip);
  }

  void _activate() {
    if (widget.active || widget.opening) {
      widget.release();
    } else if (_click.fromPointer) {
      _showTip();
    } else {
      _hideTip();
      widget.start();
    }
  }

  void _hideTip() {
    _dismiss?.cancel();
    if (_tip.isShowing) _tip.hide();
  }

  Widget _holdTip(BuildContext context) => IgnorePointer(
    child: Stack(
      children: [
        Positioned(
          width: (MediaQuery.sizeOf(context).width - 40).clamp(180.0, 296.0),
          child: CompositedTransformFollower(
            link: _anchor,
            showWhenUnlinked: false,
            targetAnchor: Alignment.topCenter,
            followerAnchor: Alignment.bottomCenter,
            offset: const Offset(0, -6),
            child: Semantics(
              liveRegion: true,
              child: Material(
                color: const Color(0xff513bc4),
                elevation: 5,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.pointer, size: 24, color: Colors.white),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.l10n.holdTip,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
              ).withMotion(context, (a) => a.fadeIn(duration: 130.ms).slideY(begin: .18, end: 0, duration: 240.ms, curve: Curves.easeOutBack)),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final label = widget.finishing
        ? l.recordFinishing
        : widget.opening
        ? l.journeyOpen
        : widget.active
        ? (widget.local ? l.journeyReleaseLocal : l.journeyRelease)
        : l.journeyHold;
    final theme = Theme.of(context).colorScheme;
    return OverlayPortal(
      controller: _tip,
      overlayChildBuilder: _holdTip,
      child: CompositedTransformTarget(
        link: _anchor,
        child: Focus(
          onFocusChange: (value) {
            if (!value && _pointer == -1) _cancel();
            if (mounted) setState(() => _focused = value);
          },
          onKeyEvent: (_, event) {
            if (event.logicalKey != LogicalKeyboardKey.space && event.logicalKey != LogicalKeyboardKey.enter) return KeyEventResult.ignored;
            if (event is KeyDownEvent) _begin(-1, event.timeStamp);
            if (event is KeyUpEvent) _end(-1, event.timeStamp);
            return KeyEventResult.handled;
          },
          child: Semantics(
            identifier: 'hold-to-speak',
            button: true,
            enabled: widget.enabled,
            container: true,
            excludeSemantics: true,
            label: widget.active && !widget.opening ? (widget.local ? l.journeyStopLocal : l.journeyStop) : label,
            // Screen reader activation is an accessible start/stop alternative.
            onTap: widget.enabled ? _activate : null,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) {
                  if (e.buttons == 1) _begin(e.pointer, e.timeStamp);
                },
                onPointerUp: (e) => _end(e.pointer, e.timeStamp),
                onPointerCancel: (e) {
                  if (_pointer == e.pointer) _cancel();
                },
                child:
                    widget.face ??
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TweenAnimationBuilder<double>(
                          duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 55),
                          tween: Tween(end: widget.active && !widget.opening && !context.reduceMotion ? widget.level.clamp(0, 1).toDouble() : 0.0),
                          builder: (context, power, child) {
                            final size = HoldButton.sizeOf(context, compact: widget.compact);
                            final active = widget.active && !widget.opening;
                            final tint = active ? const Color(0xFFFA617E) : const Color(0xFF8F7AFF);
                            final diameter = widget.opening && !context.reduceMotion ? size * .92 : size;
                            return SizedBox.square(
                              dimension: size + (widget.compact ? 16 : 32),
                              child: Center(
                                child: Container(
                                  key: const ValueKey('round-microphone'),
                                  width: diameter,
                                  height: diameter,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: _focused ? Border.all(color: theme.onSurface, width: 2) : null,
                                    boxShadow: [
                                      BoxShadow(color: tint.withValues(alpha: .16), spreadRadius: (widget.compact ? 3 : 7) + power * 4),
                                      BoxShadow(color: tint.withValues(alpha: .09), spreadRadius: (widget.compact ? 7 : 14) + power * 7),
                                      BoxShadow(color: tint.withValues(alpha: .26), blurRadius: 16, offset: const Offset(0, 4)),
                                    ],
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: !widget.enabled
                                          ? [theme.outline, theme.outline]
                                          : active
                                          ? const [Color(0xFFFF8293), Color(0xFFCC2D58)]
                                          : const [Color(0xFF9A8BFD), Color(0xFF6049E7)],
                                    ),
                                  ),
                                  child: child,
                                ),
                              ),
                            );
                          },
                          child: Icon(
                            widget.opening || widget.finishing
                                ? LucideIcons.ellipsis
                                : widget.active
                                ? LucideIcons.audioLines
                                : LucideIcons.mic,
                            color: Colors.white,
                            size: widget.compact ? 26 : 32,
                          ),
                        ),
                        if (!widget.compact && (widget.showLabel || widget.active || widget.opening || widget.finishing))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: widget.quiet
                                  ? TextStyle(color: theme.onSurface, fontWeight: FontWeight.w600, fontSize: 13, height: 1.2)
                                  : TextStyle(color: theme.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
                            ),
                          ),
                        // Beside other controls the line of the clock is always there: the round button must not
                        // move under the finger when a take starts.
                        if (widget.elapsed.isNotEmpty || (widget.quiet && !widget.compact))
                          Text(widget.elapsed.isEmpty ? ' ' : widget.elapsed, style: TextStyle(color: theme.onSurface, fontSize: 12)),
                      ],
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ReviewTakeBar extends StatelessWidget {
  const ReviewTakeBar({super.key, required this.onPlay, required this.onRestart, required this.onSend, required this.playing, this.local = false});
  final VoidCallback onPlay, onRestart, onSend;
  final bool playing, local;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 5,
      children: [
        IconButton.filledTonal(
          tooltip: playing ? l.recordStop : l.recordMyVoiceSemantics,
          onPressed: onPlay,
          icon: Icon(playing ? LucideIcons.square : LucideIcons.play, size: 18),
        ),
        TextButton.icon(onPressed: onRestart, icon: const Icon(LucideIcons.rotateCcw, size: 17), label: Text(l.journeyRestart)),
        FilledButton.icon(
          onPressed: onSend,
          icon: Icon(local ? LucideIcons.check : LucideIcons.send, size: 17),
          label: Text(local ? l.journeyKeep : l.journeySend),
        ),
      ],
    );
  }
}
