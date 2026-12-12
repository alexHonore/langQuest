import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
  });
  final bool active, opening, enabled;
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
            child: Container(
              constraints: const BoxConstraints(minHeight: 52, maxWidth: 330),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                color: !widget.enabled
                    ? theme.outline
                    : widget.active
                    ? const Color(0xffb33256)
                    : const Color(0xff604ce1),
                border: _focused ? Border.all(color: theme.onSurface, width: 2) : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.active ? LucideIcons.audioLines : LucideIcons.mic, color: Colors.white, size: 21),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                  if (widget.elapsed.isNotEmpty) ...[const SizedBox(width: 8), Text(widget.elapsed, style: const TextStyle(color: Colors.white, fontSize: 12))],
                ],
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
        FilledButton.icon(onPressed: onSend, icon: Icon(local ? LucideIcons.check : LucideIcons.send, size: 17), label: Text(local ? l.journeyKeep : l.journeySend)),
      ],
    );
  }
}
