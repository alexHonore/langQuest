import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/backend/pronunciation_report.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../../navigation/nav.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import 'accent_catalog.dart';
import 'accent_challenge.dart';
import 'accent_choice.dart';
import 'lab_sample.dart';
import 'mouth_diagram.dart';

class AccentLabScreen extends ConsumerWidget {
  const AccentLabScreen({super.key, this.challenge = false});
  final bool challenge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    final course = app.activeCourse;
    final accent = app.lab;
    if (course == null || accent == null) return const MissionUnavailable();
    final c = app.colors;
    final l = context.l10n;
    final options = accentsFor(course.track.id, course.source);
    final key = ValueKey((course.id, accent.locale));
    final region = accent.name(app.uiLanguage);
    final canChange = options.length > 1;
    Future<void> choose() async {
      ref.read(speechServiceProvider).stop();
      final choice = await showModalBottomSheet<LabAccent>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: c.surface,
        builder: (sheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: AccentChoice(options: options, selected: accent, onChanged: (a) => Navigator.of(sheet).pop(a)),
          ),
        ),
      );
      if (context.mounted && choice != null && choice != accent) {
        ref.read(appStateProvider.notifier).updateAccentLab(course.id, choice.locale);
      }
    }

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              child: Row(
                children: [
                  IconButton(tooltip: l.back, icon: const Icon(LucideIcons.arrowLeft), onPressed: () => context.popOrHome()),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(challenge ? l.labChallenge : l.labTitle, style: displayStyle(size: 21, color: c.textPrimary)),
                        ),
                        Text(course.track.name(app.uiLanguage), style: TextStyle(fontSize: 13, color: c.textSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: canChange
                        ? TextButton.icon(
                            iconAlignment: IconAlignment.end,
                            style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: c.accentText, backgroundColor: c.accentSoft),
                            onPressed: choose,
                            icon: const Icon(LucideIcons.chevronDown, size: 16),
                            label: Text(region, semanticsLabel: '${l.labChange} · $region'),
                          )
                        : Text(
                            region,
                            style: TextStyle(color: c.accentText, fontWeight: FontWeight.w600),
                          ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: challenge ? AccentChallenge(accent, key: key) : _Practice(accent, key: key),
            ),
          ],
        ),
      ),
    );
  }
}

class _Practice extends ConsumerStatefulWidget {
  const _Practice(this.accent, {super.key});
  final LabAccent accent;
  @override
  ConsumerState<_Practice> createState() => _PracticeState();
}

class _PracticeState extends ConsumerState<_Practice> {
  LabAccent get accent => widget.accent;
  late SoundDrill _sound;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final done = ref.read(appStateProvider).learner.activeEnrollment!.labPractice;
    _sound = accent.sounds.where((s) => !done.contains(accent.keyFor(s))).firstOrNull ?? accent.sounds.first;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(SoundDrill sound) {
    if (sound == _sound) return;
    setState(() => _sound = sound);
    _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final enrollment = app.learner.activeEnrollment!;
    final c = app.colors;
    final l = context.l10n;
    final sounds = accent.sounds;
    bool tried(SoundDrill sound) => enrollment.labPractice.contains(accent.keyFor(sound));
    final done = sounds.where(tried).length;

    void advance() {
      ref.read(appStateProvider.notifier).updateAccentLab(enrollment.courseId, accent.locale, practised: accent.keyFor(_sound));
      final remaining = sounds.where((s) => s != _sound && !tried(s));
      if (remaining.isNotEmpty) _select(remaining.first);
    }

    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.labSounds,
                  style: TextStyle(color: c.textSecondary, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '$done / ${sounds.length}',
                style: TextStyle(fontWeight: FontWeight.w700, color: c.accentText),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final sound in sounds) ...[
                if (sound != sounds.first) const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: sound == _sound,
                    excludeSemantics: true,
                    label: '[${sound.ipa}]${tried(sound) ? ' · ${l.pathDoneSemantics}' : ''}',
                    onTap: () => _select(sound),
                    child: Material(
                      color: sound == _sound ? c.accent : c.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: sound == _sound ? c.accent : c.border),
                      ),
                      child: InkWell(
                        key: ValueKey('drill-${sound.ipa}'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _select(sound),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              height: 52,
                              child: Center(
                                child: FittedBox(
                                  child: Text(
                                    sound.ipa,
                                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: sound == _sound ? c.onAccent : c.textPrimary),
                                  ),
                                ),
                              ),
                            ),
                            if (tried(sound))
                              Positioned(top: 4, right: 5, child: Icon(LucideIcons.check, size: 14, color: sound == _sound ? c.onAccent : c.success)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            key: ValueKey(_sound),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Gesture(_sound),
                const SizedBox(height: 12),
                LabSample(_sound),
                const SizedBox(height: 12),
                LabAudio(accent, _sound),
                const SizedBox(height: 16),
                Text(l.labTry.toUpperCase(), style: eyebrowStyle(c.accentText)),
                const SizedBox(height: 4),
                Text(_sound.tryIt, style: TextStyle(color: c.textPrimary, height: 1.4, fontSize: 15)),
                if (ref.watch(takeRecorderFactoryProvider) != null) ...[
                  const SizedBox(height: 12),
                  // No SpeechTarget: even a signed-in take remains in memory.
                  const RecordTake(centered: true, report: TakeReport.none),
                  if (app.learner.adventure)
                    Text(
                      l.recordStaysOnDevice,
                      style: TextStyle(color: c.textMuted, fontSize: 12),
                      textAlign: TextAlign.center,
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (done < sounds.length) ...[
            LearnPrimaryButton(label: tried(_sound) ? l.next : l.labPractised, icon: LucideIcons.check, onPressed: advance),
            const SizedBox(height: 12),
          ],
          ActionRow(
            icon: LucideIcons.gamepad2,
            tint: c.cyanText,
            title: l.labChallenge,
            subtitle: l.labGamePitch,
            onTap: () => context.replace('/play/accents'),
          ),
          const SizedBox(height: 14),
          Text(l.labNote, style: TextStyle(color: c.textMuted, height: 1.4, fontSize: 13)),
        ],
      ),
    );
  }
}

class _Gesture extends StatelessWidget {
  const _Gesture(this.sound);
  final SoundDrill sound;

  @override
  Widget build(BuildContext context) {
    final c = LangQuestColors.of(context);
    final narrow = MediaQuery.textScalerOf(context).scale(1) > 1.35 || MediaQuery.sizeOf(context).width < 350;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(18)),
      child: Flex(
        direction: narrow ? Axis.vertical : Axis.horizontal,
        children: [
          SizedBox(width: narrow ? 116 : 138, child: MouthDiagram(sound.place)),
          const SizedBox(width: 10),
          Flexible(
            flex: narrow ? 0 : 1,
            child: Column(
              crossAxisAlignment: narrow ? CrossAxisAlignment.center : CrossAxisAlignment.start,
              children: [
                Tooltip(
                  message: context.l10n.labIpa,
                  child: Text(
                    '[${sound.ipa}]',
                    style: TextStyle(color: c.accentText, fontWeight: FontWeight.w700, fontSize: 25),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sound.gesture,
                  textAlign: narrow ? TextAlign.center : TextAlign.start,
                  style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w600, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
