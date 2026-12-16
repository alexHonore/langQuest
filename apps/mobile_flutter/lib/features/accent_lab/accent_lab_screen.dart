import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/clip_player.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/backend/ai_rest.dart';
import '../../core/backend/pronunciation_coach.dart';
import '../../core/backend/pronunciation_report.dart';
import '../../core/layout/fit_page.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/script_fonts.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../../navigation/nav.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import 'accent_catalog.dart';
import 'accent_choice.dart';
import 'lab_sample.dart';
import 'mouth_diagram.dart';

class AccentLabScreen extends ConsumerWidget {
  const AccentLabScreen({super.key});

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
                          child: Text(l.labTitle, style: displayStyle(size: 21, color: c.textPrimary)),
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
            Expanded(child: _Practice(accent, key: key)),
          ],
        ),
      ),
    );
  }
}

enum _Phase { practice, consent, listening, compare, summary, detail }

class _Practice extends ConsumerStatefulWidget {
  const _Practice(this.accent, {super.key});
  final LabAccent accent;
  @override
  ConsumerState<_Practice> createState() => _PracticeState();
}

class _PracticeState extends ConsumerState<_Practice> {
  LabAccent get accent => widget.accent;
  late final List<List<SoundDrill>> _rounds;
  int _round = 0;
  late SoundDrill _sound;
  List<SoundDrill> get sounds => _rounds[_round];
  final _takes = <SoundDrill, KeptTake>{};
  final _assessed = <SoundDrill, PronunciationFeedback>{};
  final _self = <SoundDrill, bool>{};
  List<SoundDrill> get _pending => sounds.where((s) => !_assessed.containsKey(s) && !_self.containsKey(s)).toList();
  bool _success(SoundDrill s) {
    final feedback = _assessed[s];
    if (feedback == null) return _self[s] == true;
    return feedback.matchesTarget &&
        (feedback.band == PronunciationBand.nativeLike || feedback.band == PronunciationBand.clearAccent) &&
        feedback.words.every((w) => w.sound == WordSound.good);
  }

  late final ClipPlayer? _player;
  late final SpeechService _speech;
  _Phase _phase = _Phase.practice;
  bool _failed = false;
  bool _playing = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    final app = ref.read(appStateProvider);
    _rounds = accent.rounds(app.activeCourse!.track.id);
    _sound = sounds.first;
    _speech = ref.read(speechServiceProvider);
    _player = ref.read(clipPlayerFactoryProvider)?.call();
    _speech.addStopListener(_stopPreview);
  }

  void _stopPreview() {
    _player?.stop();
    if (_playing && mounted) setState(() => _playing = false);
  }

  @override
  void dispose() {
    _speech.removeStopListener(_stopPreview);
    _player?.dispose();
    super.dispose();
  }

  void _show(_Phase phase, {SoundDrill? sound, int? round}) {
    _speech.stop();
    setState(() {
      _phase = phase;
      _failed = false;
      _request++;
      if (round != null) {
        _round = round;
        _sound = sounds.where((s) => !_takes.containsKey(s)).firstOrNull ?? sounds.first;
      }
      if (sound != null) _sound = sound;
    });
  }

  void _forget(SoundDrill s) {
    _takes.remove(s);
    _assessed.remove(s);
    _self.remove(s);
  }

  void _capture(Uint8List wav, double? peak) {
    final app = ref.read(appStateProvider);
    final course = app.activeCourse!;
    final match = course.missions.expand((m) => m.expressions).where((e) => e.text == _sound.line && app.content.referenceFor(e.id) != null).firstOrNull;
    final id = match?.id;
    setState(() {
      _forget(_sound);
      _takes[_sound] = KeptTake(
        phraseId: id ?? _sound.line,
        referenceId: id == null ? '' : app.content.referenceFor(id)!,
        wav: wav,
        peakLevelDb: peak,
        at: DateTime.now(),
      );
    });
    ref.read(appStateProvider.notifier).updateAccentLab(course.id, accent.locale, practised: accent.keyFor(_sound));
  }

  Future<void> _playTake() async {
    final stop = _playing;
    _speech.stop();
    if (stop || _player == null) return;
    final token = _speech.generation;
    setState(() => _playing = true);
    final url = Uri.dataFromBytes(_takes[_sound]!.wav, mimeType: 'audio/wav').toString();
    final ok = await playClip(_player, url);
    if (!mounted || token != _speech.generation) return;
    setState(() => _playing = false);
    if (!ok) _speech.unavailable();
  }

  void _compareNext() {
    if (_pending.isEmpty) {
      _show(_Phase.summary);
    } else {
      _show(_Phase.compare, sound: _pending.first);
    }
  }

  Future<void> _verify(PronunciationReporter reporter) async {
    if (_phase != _Phase.consent) return;
    final submitted = {for (final s in _pending) s: _takes[s]!};
    _show(_Phase.listening);
    final request = _request;
    try {
      if (ref.read(aiRestProvider.notifier).restingAt(DateTime.now())) throw const PronunciationReportUnavailable('resting');
      final report = await reporter
          .report(chapterKey: accentLabReportKey, missionKey: accentLabReportKey, takes: submitted.values.toList())
          .timeout(const Duration(seconds: 60));
      if (!mounted || request != _request) return;
      for (final entry in submitted.entries) {
        final match = report.lineOf(entry.value.phraseId);
        if (match != null) _assessed[entry.key] = match.feedback;
      }
      if (_assessed.keys.any(submitted.containsKey)) {
        _compareNext();
        return;
      }
    } catch (_) {
      // Unavailable, throttled and empty reports are unverified, never misses.
    }
    if (!mounted || request != _request) return;
    _show(_Phase.consent);
    setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final l = context.l10n;
    final c = app.colors;
    final small = MediaQuery.sizeOf(context).height < 720;
    final gap = SizedBox(height: small ? 4 : 10);
    final count = sounds.where(_takes.containsKey).length;
    final recorded = _takes.containsKey(_sound);
    final complete = count == sounds.length;
    final hasMic = ref.watch(takeRecorderFactoryProvider) != null;
    final reporter = ref.watch(pronunciationReporterProvider);
    final automatic = reporter != null && _pending.every((s) => _takes[s]?.referenceId.isNotEmpty == true);
    final misses = sounds.where((s) => !_success(s)).toList();
    final feedback = _assessed[_sound];
    Widget title(String value) => Semantics(
      header: true,
      child: Text(
        value,
        style: displayStyle(size: small ? 21 : 24, color: c.textPrimary),
        textAlign: TextAlign.center,
      ),
    );
    Widget note(String value) => Text(
      value,
      style: TextStyle(color: c.textSecondary, height: 1.35, fontSize: 14),
      textAlign: TextAlign.center,
    );
    Widget primary(String value, VoidCallback onTap, {IconData icon = LucideIcons.arrowRight}) =>
        LearnPrimaryButton(label: value, icon: icon, onPressed: onTap);
    Widget stack(List<Widget> children) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    void advance() {
      if (!complete) {
        _show(_Phase.practice, sound: sounds.firstWhere((s) => !_takes.containsKey(s)));
      } else if (_pending.isEmpty) {
        _show(_Phase.summary);
      } else if (automatic) {
        _show(_Phase.consent);
      } else {
        _compareNext();
      }
    }

    void repeat(List<SoundDrill> drills) {
      for (final s in drills) {
        _forget(s);
      }
      _show(_Phase.practice, sound: drills.first);
    }

    Widget playMine() => TextButton.icon(
      onPressed: _player == null ? null : _playTake,
      icon: Icon(_playing ? LucideIcons.square : LucideIcons.play, size: 18),
      label: Text(_playing ? l.recordStop : l.recordMyVoice),
    );

    Widget practice() {
      final top = Row(
        children: [
          IconButton(
            onPressed: _round == 0 ? null : () => _show(_Phase.practice, round: _round - 1),
            tooltip: l.abcPrevious,
            icon: const Icon(LucideIcons.chevronLeft, size: 20),
          ),
          Expanded(
            child: Text(
              l.abcRound(_round + 1, _rounds.length),
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textSecondary, fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            '$count / 4',
            style: TextStyle(fontWeight: FontWeight.w700, color: c.accentText),
          ),
          IconButton(
            onPressed: _round + 1 == _rounds.length ? null : () => _show(_Phase.practice, round: _round + 1),
            tooltip: l.abcNext,
            icon: const Icon(LucideIcons.chevronRight, size: 20),
          ),
        ],
      );
      final tabs = Row(
        children: [
          for (final s in sounds) ...[
            if (s != sounds.first) const SizedBox(width: 7),
            Expanded(
              child: Semantics(
                button: true,
                selected: s == _sound,
                excludeSemantics: true,
                label: '[${s.ipa}]${_takes.containsKey(s) ? ' · ${l.labReady}' : ''}',
                onTap: () => _show(_Phase.practice, sound: s),
                child: Material(
                  color: s == _sound ? c.accent : c.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                    side: BorderSide(color: s == _sound ? c.accent : c.border),
                  ),
                  child: InkWell(
                    key: ValueKey('drill-${s.ipa}'),
                    borderRadius: BorderRadius.circular(15),
                    onTap: () => _show(_Phase.practice, sound: s),
                    child: SizedBox(
                      height: small ? 48 : 52,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Text(
                            s.ipa,
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: s == _sound ? c.onAccent : c.textPrimary),
                          ),
                          if (_takes.containsKey(s))
                            Positioned(right: 4, top: 4, child: Icon(LucideIcons.mic, size: 13, color: s == _sound ? c.onAccent : c.success)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      );
      return stack([
        top,
        tabs,
        gap,
        SurfaceCard(
          key: ValueKey(_sound),
          padding: EdgeInsets.all(small ? 8 : 14),
          child: stack([
            _Gesture(_sound),
            gap,
            LabSample(_sound),
            gap,
            LabAudio(accent, _sound, player: _player),
            gap,
            if (!small) Text(l.labTry.toUpperCase(), style: eyebrowStyle(c.accentText)),
            Text(
              _sound.tryIt,
              style: TextStyle(color: c.textPrimary, height: 1.28, fontSize: small ? 14 : 15),
            ),
            gap,
            if (hasMic) ...[
              RecordTake(
                centered: true,
                report: TakeReport.none,
                onLocalTake: _capture,
                onRecordStart: () {
                  if (_takes.containsKey(_sound)) setState(() => _forget(_sound));
                },
              ),
              if (!recorded && !small && app.learner.adventure)
                Text(
                  l.recordStaysOnDevice,
                  style: TextStyle(color: c.textMuted, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
            ] else
              note(l.labPracticeOnly),
          ]),
        ),
        if (recorded) ...[gap, primary(complete ? l.labFinish : l.next, advance, icon: complete ? LucideIcons.listChecks : LucideIcons.arrowRight)],
      ]);
    }

    Widget overview() => stack([
      title(l.labOverview),
      gap,
      Row(
        children: [
          for (final pair in [(l.reportWentWell, 4 - misses.length, c.success), (l.reportToWork, misses.length, c.warning)])
            Expanded(
              child: Column(
                children: [
                  Text('${pair.$2}', style: displayStyle(size: 30, color: pair.$3)),
                  Text(
                    pair.$1,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
        ],
      ),
      gap,
      SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: stack([
          for (final s in sounds)
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                key: ValueKey('review-${s.ipa}'),
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: Icon(_success(s) ? LucideIcons.circleCheck : LucideIcons.rotateCcw, color: _success(s) ? c.success : c.warning),
                title: Text(
                  '[${s.ipa}]  ${s.reading ?? s.line}',
                  style: Theme.of(context).textTheme.titleMedium!.copyWith(color: c.textPrimary, fontFamilyFallback: scriptFontFallback),
                ),
                subtitle: Text(_success(s) ? l.labClear : l.labAgain),
                trailing: const Icon(LucideIcons.chevronRight, size: 18),
                onTap: () => _show(_Phase.detail, sound: s),
              ),
            ),
        ]),
      ),
      gap,
      note([if (sounds.any(_assessed.containsKey)) l.labAi, if (sounds.any(_self.containsKey)) l.labSelf].join(' · ')),
      gap,
      if (misses.isNotEmpty) primary(l.labReplay, () => repeat(misses), icon: LucideIcons.rotateCcw),
      if (_round + 1 < _rounds.length) ...[
        if (misses.isNotEmpty) gap,
        primary(l.abcNext, () => _show(_Phase.practice, round: _round + 1)),
      ] else
        primary(l.practiseSayingDone, () => context.popOrHome(), icon: LucideIcons.check),
      TextButton(onPressed: () => repeat(sounds), child: Text(l.labRepeat)),
    ]);

    final content = switch (_phase) {
      _Phase.practice => practice(),
      _Phase.consent => stack([
        Icon(LucideIcons.audioLines, size: 56, color: c.accentText),
        gap,
        title(l.labReady),
        gap,
        if (_failed) note(l.labFailed),
        note(l.labPrivacy),
        gap,
        if (automatic) primary(_failed ? l.reportRetry : l.labSend, () => _verify(reporter), icon: LucideIcons.send),
        TextButton(onPressed: _compareNext, child: Text(l.labLocal)),
      ]),
      _Phase.listening => stack([const Center(child: CircularProgressIndicator()), gap, note(l.reportListening(_pending.length))]),
      _Phase.summary => overview(),
      _Phase.compare || _Phase.detail => stack([
        title(_phase == _Phase.compare ? '${l.labSelf} · ${sounds.indexOf(_sound) + 1}/4' : l.reportTitle),
        gap,
        SurfaceCard(
          padding: const EdgeInsets.all(12),
          child: stack([
            if (_phase == _Phase.compare || feedback == null) _Gesture(_sound),
            gap,
            LabSample(_sound, compact: true),
            gap,
            LabAudio(accent, _sound, player: _player),
            Center(child: playMine()),
            if (feedback != null) ...[
              note(l.labAi),
              PronunciationPanel(feedback: feedback, showNote: false, centered: true),
              if (feedback.heard.isNotEmpty && !feedback.matchesTarget) note(l.verdictHeard(feedback.heard)),
              if (feedback.tip.isEmpty) note(_sound.tryIt),
            ] else if (_phase == _Phase.detail) ...[
              note('${l.labSelf} · ${_success(_sound) ? l.labClear : l.labAgain}'),
              gap,
              note(_sound.tryIt),
            ] else
              note(l.labCompare),
          ]),
        ),
        gap,
        if (_phase == _Phase.compare)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              for (final clear in [false, true])
                OutlinedButton.icon(
                  onPressed: () {
                    _self[_sound] = clear;
                    _compareNext();
                  },
                  icon: Icon(clear ? LucideIcons.check : LucideIcons.rotateCcw, size: 18),
                  label: Text(clear ? l.labClear : l.labAgain),
                ),
            ],
          )
        else ...[
          primary(l.labOverview, () => _show(_Phase.summary), icon: LucideIcons.listChecks),
          TextButton(onPressed: () => repeat([_sound]), child: Text(l.journeyRestart)),
        ],
      ]),
    };
    return FitPage(
      key: ValueKey((_phase, _sound)),
      alignment: _phase == _Phase.practice ? Alignment.topCenter : Alignment.center,
      padding: EdgeInsets.fromLTRB(small ? 10 : 16, 0, small ? 10 : 16, small ? 6 : 12),
      minimumScale: .83,
      child: content,
    );
  }
}

class _Gesture extends StatelessWidget {
  const _Gesture(this.sound);
  final SoundDrill sound;

  @override
  Widget build(BuildContext context) {
    final c = LangQuestColors.of(context);
    final narrow = MediaQuery.textScalerOf(context).scale(1) > 1.35;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(18)),
      child: Flex(
        direction: narrow ? Axis.vertical : Axis.horizontal,
        children: [
          SizedBox(
            width: narrow
                ? 116
                : MediaQuery.sizeOf(context).height < 710
                ? 90
                : 128,
            child: MouthDiagram(sound.place),
          ),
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
