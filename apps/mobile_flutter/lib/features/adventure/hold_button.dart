import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/layout/motion.dart';
import '../../l10n/l10n.dart';

/// A single pointer owns the microphone. Capture starts on down (important for
/// browser permissions). Neither releasing the pointer nor losing focus sends it.
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.active,
    required this.start,
    required this.release,
    required this.cancel,
    this.opening = false,
    this.elapsed = '',
    this.enabled = true,
    this.level = 0,
    this.compact = false,
  });
  final bool active, opening, enabled, compact;
  final double level;
  final VoidCallback start, release, cancel;
  final String elapsed;
  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> with WidgetsBindingObserver {
  int? _pointer;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) _cancel();
  }

  void _cancel() {
    _pointer = null;
    if (mounted && widget.active) widget.cancel();
  }

  void _begin(int pointer) {
    if (!widget.enabled || widget.active || _pointer != null) return;
    _pointer = pointer;
    widget.start();
  }

  void _end(int pointer) {
    if (_pointer != pointer) return;
    _pointer = null;
    widget.release();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final label = widget.opening
        ? l.journeyOpen
        : widget.active
        ? l.journeyRelease
        : l.journeyHold;
    final theme = Theme.of(context).colorScheme;
    return Focus(
      onFocusChange: (value) {
        if (!value && _pointer == -1) _cancel();
        if (mounted) setState(() => _focused = value);
      },
      onKeyEvent: (_, event) {
        if (event.logicalKey != LogicalKeyboardKey.space && event.logicalKey != LogicalKeyboardKey.enter) return KeyEventResult.ignored;
        if (event is KeyDownEvent) _begin(-1);
        if (event is KeyUpEvent) _end(-1);
        return KeyEventResult.handled;
      },
      child: Semantics(
        button: true,
        enabled: widget.enabled,
        container: true,
        excludeSemantics: true,
        label: widget.active ? l.journeyStop : l.journeyHold,
        // Screen reader activation is an accessible start/stop alternative.
        onTap: !widget.enabled
            ? null
            : widget.active
            ? widget.release
            : widget.start,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              if (e.buttons == 1) _begin(e.pointer);
            },
            onPointerUp: (e) => _end(e.pointer),
            onPointerCancel: (e) {
              if (_pointer == e.pointer) _cancel();
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
                  tween: Tween(end: widget.active && !widget.opening && !context.reduceMotion ? widget.level.clamp(0, 1).toDouble() : 0.0),
                  builder: (context, power, child) {
                    final size = widget.compact
                        ? 60.0
                        : MediaQuery.sizeOf(context).height < 690
                        ? 64.0
                        : 82.0;
                    final active = widget.active;
                    final tint = active ? const Color(0xFFFA617E) : const Color(0xFF8F7AFF);
                    return SizedBox.square(
                      dimension: size + (widget.compact ? 16 : 32),
                      child: Center(
                        child: Container(
                          key: const ValueKey('round-microphone'),
                          width: size,
                          height: size,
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
                    widget.opening
                        ? LucideIcons.ellipsis
                        : widget.active
                        ? LucideIcons.audioLines
                        : LucideIcons.mic,
                    color: Colors.white,
                    size: widget.compact ? 26 : 32,
                  ),
                ),
                if (!widget.compact)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.onSurface, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                if (widget.elapsed.isNotEmpty) Text(widget.elapsed, style: TextStyle(color: theme.onSurface, fontSize: 12)),
              ],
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
        FilledButton.icon(onPressed: onSend, icon: Icon(local ? LucideIcons.check : LucideIcons.send, size: 17), label: Text(local ? l.journeyKeep : l.journeySend)),
      ],
    );
  }
}
