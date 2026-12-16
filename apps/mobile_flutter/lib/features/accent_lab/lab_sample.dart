import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/take_recorder.dart';
import '../../core/backend/server_voice.dart';
import '../../core/content/script_display.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/script_fonts.dart';
import '../../l10n/l10n.dart';
import 'accent_catalog.dart';

/// Highlight the same sound when
/// the learner chose Arabizi or a Latin reading instead of Cyrillic.
class LabSample extends ConsumerWidget {
  const LabSample(this.sound, {super.key, this.compact = false});
  final SoundDrill sound;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    final track = app.activeCourse!.track;
    final form = writtenAs(app.scriptDisplay, sound.line, sound.reading);
    Widget phrase(String text, {bool small = false}) {
      final latin = text == sound.reading;
      final mark = latin ? sound.latinFocus! : sound.focus;
      final start = sound.last ? text.lastIndexOf(mark) : text.indexOf(mark);
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(text: text.substring(0, start)),
            TextSpan(
              text: mark,
              style: TextStyle(
                color: app.colors.accentText,
                decoration: TextDecoration.underline,
                decorationColor: app.colors.accentText,
                decorationThickness: 2,
                fontWeight: FontWeight.w800,
              ),
            ),
            TextSpan(text: text.substring(start + mark.length)),
          ],
        ),
        semanticsLabel: '$text · $mark',
        textAlign: TextAlign.center,
        textDirection: !latin && track.rtl ? TextDirection.rtl : TextDirection.ltr,
        style: TextStyle(
          fontSize: small
              ? 16
              : compact
              ? 18
              : 24,
          fontWeight: FontWeight.w600,
          color: small ? app.colors.textSecondary : app.colors.textPrimary,
          fontFamilyFallback: fontFallbackFor(track),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        phrase(form.lead),
        if (form.under case final text?) phrase(text, small: true),
        if (!compact) ...[
          const SizedBox(height: 3),
          Text(
            sound.meaning,
            textAlign: TextAlign.center,
            style: TextStyle(color: app.colors.textSecondary),
          ),
        ],
      ],
    );
  }
}

/// Prefer a matching regional voice. If the device lacks it, explicitly
/// identify the course model as a separate example of the same phrase.
class LabAudio extends ConsumerStatefulWidget {
  const LabAudio(this.accent, this.sound, {super.key});
  final LabAccent accent;
  final SoundDrill sound;

  @override
  ConsumerState<LabAudio> createState() => _LabAudioState();
}

class _LabAudioState extends ConsumerState<LabAudio> {
  late final SpeechService _speech = ref.read(speechServiceProvider);

  @override
  void initState() {
    super.initState();
    _speech.addStopListener(_stopped);
  }

  bool? _playingSlow;
  void _stopped() {
    if (mounted && _playingSlow != null) setState(() => _playingSlow = null);
  }

  @override
  void dispose() {
    _speech.removeStopListener(_stopped);
    _speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final colors = LangQuestColors.of(context);
    final accent = widget.accent;
    final course = ref.watch(appStateProvider).activeCourse!;
    final voice = ref.watch(bundledVoiceProvider);
    final id = voice == null ? null : course.missions.expand((m) => m.expressions).where((e) => e.text == widget.sound.line && voice.has(e.id)).firstOrNull?.id;
    final device = (!accent.courseAudio || id == null) && accent.locale != 'ary-MA' && ref.watch(voiceAvailableProvider(accent.locale)).asData?.value == true;
    final regionalExample = !device && !accent.courseAudio;
    if (!device && id != null) voice?.prepare(id);
    final courseModel = accentsFor(course.track.id, course.source).first;
    final label = device
        ? l.labDevice
        : regionalExample
        ? '${l.labCourseVoice} · ${courseModel.name(ref.watch(appStateProvider).uiLanguage)}'
        : l.syntheticVoice;
    if (id == null && !device) {
      return Text(
        l.audioUnavailable,
        textAlign: TextAlign.center,
        style: TextStyle(color: colors.textMuted, fontSize: 13),
      );
    }

    Future<void> play(bool slow) async {
      final stop = _playingSlow == slow;
      _speech.stop();
      if (!mounted || stop || recordingsInProgress.value > 0 || previewsInProgress.value > 0) return;
      setState(() => _playingSlow = slow);
      try {
        if (!device && id != null) {
          final token = _speech.generation;
          if (!await voice!.speak(id, slow: slow) && mounted && token == _speech.generation) {
            await _speech.recover(widget.sound.line, course.track.voiceLocale, slow: slow);
          }
        } else {
          await _speech.speak(widget.sound.line, locale: accent.locale, slow: slow);
        }
      } finally {
        if (_playingSlow == slow) _stopped();
      }
    }

    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final slow in [false, true])
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  minimumSize: const Size(48, 48),
                  backgroundColor: colors.accentSoft,
                  foregroundColor: colors.accentText,
                ),
                onPressed: () => play(slow),
                icon: Icon(
                  _playingSlow == slow
                      ? LucideIcons.square
                      : slow
                      ? LucideIcons.turtle
                      : LucideIcons.volume2,
                  size: 18,
                ),
                label: Text(
                  _playingSlow == slow
                      ? l.recordStop
                      : slow
                      ? l.listenSlowly
                      : l.listen,
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Tooltip(
          message: l.labNote,
          child: Text(label, style: TextStyle(fontSize: 12, color: colors.textMuted)),
        ),
      ],
    );
  }
}
