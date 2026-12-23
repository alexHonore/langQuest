import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/backend/account.dart';
import '../../core/backend/pronunciation_coach.dart';
import '../../core/backend/pronunciation_report.dart';
import '../../core/backend/server_voice.dart';
import '../../core/audio/take_recorder.dart';
import '../../core/backend/speech_check.dart';
import '../../core/layout/motion.dart';
import '../../core/platform/browser_kind.dart';
import '../../core/platform/recorder.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/services/speaking_stats.dart';
import '../../core/services/speech_service.dart';
import '../../l10n/l10n.dart';
import 'learn_widgets.dart';
import '../adventure/hold_button.dart';

/// Makes the recorder for one take; null where recording is not available, and the record action is then not shown
/// (CONVENTIONS §8: visible means usable).
final takeRecorderFactoryProvider = Provider<TakeRecorder Function()?>((ref) {
  if (!canRecordTakes) return null;
  prepareTakeRecorder();
  return createTakeRecorder;
});

enum _Take { idle, starting, recording, finishing, recorded, tooShort, silent, interrupted, blocked, noMicrophone, failed }

/// What a take of a speaking step came to: [recorded] (nothing could check it), [understood] or [notUnderstood] by the
/// server (a take it was unsure about counts as not understood: try again), or [unchecked] (the check failed).
enum TakeOutcome { recorded, understood, notUnderstood, unchecked }

/// "Can't speak now": speaking steps stop asking for a take for 15 minutes (a noisy place, no microphone at hand).
class SpeakingPause extends Notifier<DateTime?> {
  static const length = Duration(minutes: 15);

  @override
  DateTime? build() => null;

  void pause() => state = ref.read(clockProvider)().add(length);

  bool get active => state != null && ref.read(clockProvider)().isBefore(state!);
}

final speakingPauseProvider = NotifierProvider<SpeakingPause, DateTime?>(SpeakingPause.new);

/// Record yourself saying the line, then hear your take next to the reference voice: listen / record / compare
/// (ADR-006). No score, no level after the take, only the microphone level while recording, and a take whose loudest
/// moment stays under the server's silence floor is called what it is ("I didn't hear anything").
///
/// With a [check] and a signed-in learner whose course the server can check ([speechCheckerProvider]), the take is
/// sent to the server, which says whether its meaning came across: understood, not quite (with what it heard), or
/// unsure. That is a verdict on meaning, never a pronunciation score. Otherwise the take stays in memory on this device.
/// Either way it is dropped here when the line changes or the screen closes.
class RecordTake extends ConsumerStatefulWidget {
  /// The reference voice's locale: the comparison hint names Listen only when the device has that voice.
  final String? voiceLocale;

  /// Centered (the mission's answer card) or aligned to the start (the scene's line card).
  final bool centered;

  /// The phrase the take should say: checked by the server where it can.
  final SpeechTarget? check;

  /// Each verdict of the server on a take of this line.
  final ValueChanged<SpeechVerdict>? onVerdict;
  // Full alternative replies for a spoken prompt. They can satisfy
  // local practice, but are not a recording of the reference phrase.
  final bool Function(String)? isEquivalent;
  final VoidCallback? onEquivalent;

  /// What each take came to (a speaking step moves on with it).
  final ValueChanged<TakeOutcome>? onTake;
  final VoidCallback? onRecordStart;

  /// A local practice screen can keep a copy for comparison after the
  /// recorder is unmounted. This path never starts a lesson speech check.
  final void Function(Uint8List wav, double? peak)? onLocalTake;

  /// Hide optional onward actions while a take awaits a verdict or confirmation.
  final ValueChanged<bool>? onPending;

  /// Advance a structured exercise after [maxAttempts] unsuccessful replies.
  final VoidCallback? onAttemptLimit;

  final VoidCallback? onContinueWithoutRecording;

  /// The AI pronunciation report the take is kept for (signed in, where the server checks takes): its mission's by
  /// default, made once at the end of the mission (no model call per take); a focused redo's; or none.
  final TakeReport report;
  final LessonSpeech? lesson;

  /// Other ways to answer, as controls standing on each side of the hold button (write the answer, go on without a
  /// take). They wait there while nothing is being recorded or checked, and stay under the verdict of a take.
  final Widget? leading, trailing;

  const RecordTake({
    super.key,
    this.voiceLocale,
    this.centered = false,
    this.check,
    this.onVerdict,
    this.isEquivalent,
    this.onEquivalent,
    this.onTake,
    this.onRecordStart,
    this.onLocalTake,
    this.onPending,
    this.onAttemptLimit,
    this.onContinueWithoutRecording,
    this.report = TakeReport.mission,
    this.lesson,
    this.leading,
    this.trailing,
  });

  /// A take stops by itself after this long: a line takes a few seconds; this ends a forgotten recording.
  static const maxTake = Duration(seconds: 15);

  /// Classic uses two taps. A deliberate hold can be a single short word.
  static const minTake = Duration(milliseconds: 500);

  static const minCapturedWord = Duration(milliseconds: 220);
  static bool tooShort(RecordedTake take, {required bool held}) => take.duration < (held ? minCapturedWord : minTake);

  /// Per speaking prompt. Silence and unavailable checks do not cost a try.
  static const maxAttempts = 5;

  @override
  ConsumerState<RecordTake> createState() => _RecordTakeState();
}

class _RecordTakeState extends ConsumerState<RecordTake> {
  _Take _state = _Take.idle;
  TakeRecorder? _recorder;
  RecordedTake? _take;
  StreamSubscription<double>? _levels;
  Timer? _limit;
  Timer? _tick;
  Timer? _advance;
  int _attempts = 0;

  /// Tenths of a second since the take started (counted by the timer that redraws the clock).
  int _tenths = 0;
  double _level = minLevelDbfs;
  bool _playing = false;

  /// The server is checking the take.
  bool _checking = false;
  bool _submitted = false;

  /// The server's verdict on the take; null before (or without) a check.
  SpeechVerdict? _verdict;

  /// The check could not be made: the learner compares by ear.
  bool _checkFailed = false;

  SpeechTarget? get _target {
    final original = widget.check;
    if (original == null || original.excerpt != null) return original;
    final id = ref.read(appStateProvider).content.referenceFor(original.expressionId);
    if (id == null || id == original.expressionId) return id == null ? null : original;
    final parts = id.split(':');
    return SpeechTarget(expressionId: id, chapterKey: parts.first, missionKey: parts[1]);
  }

  @override
  void dispose() {
    _advance?.cancel();
    _endRecording();
    _take?.dispose();
    super.dispose();
  }

  /// Stops the timers and releases the microphone.
  void _endRecording() {
    _limit?.cancel();
    _tick?.cancel();
    unawaited(_levels?.cancel());
    _levels = null;
    final recorder = _recorder;
    _recorder = null;
    if (recorder != null) unawaited(recorder.dispose());
  }

  Future<void> _start() async {
    final create = ref.read(takeRecorderFactoryProvider);
    if (create == null || _state == _Take.finishing || _state == _Take.starting || _state == _Take.recording) return;
    widget.onRecordStart?.call();
    _take?.dispose();
    _take = null;
    // The reference voice must not end up in the take.
    unawaited(ref.read(speechServiceProvider).stop());
    final recorder = create();
    _recorder = recorder;
    setState(() {
      _submitted = false;
      _state = _Take.starting;
      _playing = false;
      _level = minLevelDbfs;
      _checking = false;
      _verdict = null;
      _checkFailed = false;
    });
    final failure = await _open(recorder);
    // Closed meanwhile, or another take started: this one must not keep the microphone.
    if (!mounted || _recorder != recorder) {
      unawaited(recorder.dispose());
      return;
    }
    if (failure != null) {
      _endRecording();
      setState(() => _state = failure);
      return;
    }
    _tenths = 0;
    var firstLevel = true;
    _levels = recorder.levels.listen(
      (level) {
        _level = level;
        if (firstLevel && mounted && _recorder == recorder) {
          firstLevel = false;
          setState(() {});
        }
      },
      onDone: () {
        if (mounted && _recorder == recorder) {
          _endRecording();
          setState(() => _state = _Take.interrupted);
        }
      },
    );
    _tick = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(() => _tenths++);
    });
    _limit = Timer(RecordTake.maxTake, () => _stop(timedOut: true));
    setState(() => _state = _Take.recording);
  }

  /// Starts [recorder]: null once it records, else why it cannot. (A helper returning the outcome, rather than a local
  /// assigned in a catch clause and read by a closure: dart2js miscompiled that shape in `_start`.)
  static Future<_Take?> _open(TakeRecorder recorder) async {
    try {
      await recorder.start();
      return null;
    } on RecorderException catch (e) {
      return switch (e.failure) {
        RecorderFailure.blocked => _Take.blocked,
        RecorderFailure.noMicrophone => _Take.noMicrophone,
        RecorderFailure.failed => _Take.failed,
      };
    } catch (_) {
      return _Take.failed;
    }
  }

  /// Stops [recorder]: its take, or null when there is none.
  static Future<RecordedTake?> _close(TakeRecorder recorder) async {
    try {
      return await recorder.stop();
    } catch (_) {
      return null;
    }
  }

  Future<void> _stop({bool timedOut = false}) async {
    final recorder = _recorder;
    if (recorder == null || _state != _Take.recording) return;
    _recorder = null;
    setState(() => _state = _Take.finishing);
    _limit?.cancel();
    _tick?.cancel();
    unawaited(_levels?.cancel());
    _levels = null;
    final take = await _close(recorder);
    unawaited(recorder.dispose());
    if (!mounted) {
      take?.dispose();
      return;
    }
    final held = ref.read(appStateProvider).learner.adventure;
    if (take == null) {
      setState(() => _state = _Take.failed);
    } else if (RecordTake.tooShort(take, held: held)) {
      take.dispose();
      setState(() => _state = held ? _Take.tooShort : _Take.idle);
    } else if (isSilentTake(take.peakLevelDb)) {
      take.dispose();
      setState(() => _state = _Take.silent);
    } else {
      _take = take;
      widget.onPending?.call(true);
      setState(() => _state = _Take.recorded);
      // A timer ending a forgotten hold is not a deliberate release.
      if (!timedOut || !held) _submit();
    }
  }

  void _submit() {
    final take = _take;
    if (take == null || _checking || (_submitted && !_checkFailed)) return;
    if (_checkFailed) {
      // Explicit retry of this same clip. Do not send a second request in
      // the background or turn a lost connection into a practice miss.
      if (_target == null || ref.read(speechCheckerProvider) == null) return;
      widget.onRecordStart?.call();
      widget.onPending?.call(true);
    }
    if (_playing) take.stop();
    setState(() {
      _submitted = true;
      _checkFailed = false;
      _playing = false;
    });
    if (_target != null && ref.read(speechCheckerProvider) != null) {
      unawaited(_check(take));
    } else {
      widget.onPending?.call(false);
      if (widget.check case final target?) widget.lesson?.record(target, null);
      if (widget.onLocalTake != null) unawaited(_copyLocal(take));
      widget.onTake?.call(TakeOutcome.recorded);
    }
  }

  Future<void> _copyLocal(RecordedTake take) async {
    final wav = await _wavOf(take);
    if (!mounted || _take != take) return;
    if (wav == null || wav.length <= 44) {
      _discard();
      setState(() => _state = _Take.failed);
      return;
    }
    widget.onLocalTake?.call(wav, take.peakLevelDb);
  }

  void _discard() {
    widget.onPending?.call(false);
    if (_submitted) widget.onRecordStart?.call();
    _endRecording();
    _take?.dispose();
    _take = null;
    setState(() {
      _state = _Take.idle;
      _submitted = false;
      _playing = false;
      _verdict = null;
      _checkFailed = false;
    });
  }

  void _cancelHold(HoldCancellation reason) {
    // A late pointer cancellation must not clear a permission error or a
    // recording that is already being finalised after a real release.
    if (_state != _Take.starting && _state != _Take.recording) return;
    _endRecording();
    setState(() => _state = reason == HoldCancellation.tap ? _Take.idle : _Take.interrupted);
  }

  void _release() {
    if (_state == _Take.starting) {
      // A permission prompt or device startup outlasted the hold.
      _endRecording();
      setState(() => _state = _Take.tooShort);
    } else if (_state == _Take.recording) {
      unawaited(_stop());
    }
  }

  /// Has the server check [take] when this line has a target and the course can be checked.
  Future<void> _check(RecordedTake take) async {
    final checker = ref.read(speechCheckerProvider);
    final target = _target;
    if (checker == null || target == null) return;
    setState(() => _checking = true);
    final verdict = await _assess(checker, take, target);
    // Another take started meanwhile, or the line closed: this verdict is about nothing on screen.
    if (!mounted || _take != take) return;
    if (widget.onEquivalent != null &&
        verdict?.heard != null &&
        (verdict!.understood || verdict.kind == SpeechVerdictKind.notUnderstood) &&
        widget.isEquivalent?.call(verdict.heard!) == true) {
      final practice = SpeechVerdict(SpeechVerdictKind.understood, heard: verdict.heard);
      widget.lesson?.record(widget.check!, practice, equivalent: true);
      setState(() {
        _verdict = practice;
        _checking = false;
        _attempts = 0;
      });
      widget.onPending?.call(false);
      widget.onEquivalent!();
      return;
    }
    // The next line can replace this widget as soon as the verdict arrives.
    // Finish preparing the report audio first, including the very last line.
    if (verdict?.kind != SpeechVerdictKind.noSpeech && (verdict != null || widget.lesson == null)) {
      await _keepForReport(take);
      if (!mounted || _take != take) return;
    }
    final limited = widget.onAttemptLimit != null && ref.read(appStateProvider).learner.adventure;
    final missed = verdict?.kind == SpeechVerdictKind.notUnderstood || verdict?.kind == SpeechVerdictKind.unsure;
    if (limited && missed) _attempts++;
    if (verdict?.understood == true) _attempts = 0;
    final deferred = _attempts >= RecordTake.maxAttempts;
    if (!deferred) widget.onPending?.call(false);
    if (verdict?.kind == SpeechVerdictKind.noSpeech) {
      take.dispose();
      _take = null;
      setState(() {
        _checking = false;
        _state = _Take.silent;
      });
    } else {
      widget.lesson?.record(widget.check!, verdict, deferred: deferred);
      if (deferred) {
        _advance = Timer(const Duration(milliseconds: 1450), () {
          if (!mounted || _take != take) return;
          widget.onPending?.call(false);
          widget.onAttemptLimit?.call();
        });
      } else {
        widget.onTake?.call(switch (verdict?.kind) {
          null => TakeOutcome.unchecked,
          SpeechVerdictKind.understood => TakeOutcome.understood,
          _ => TakeOutcome.notUnderstood,
        });
      }
      setState(() {
        _checking = false;
        _verdict = verdict;
        _checkFailed = verdict == null;
      });
    }
    if (verdict != null) {
      // Progress counts the takes the server judged, and how many it understood.
      final courseId = ref.read(appStateProvider).activeCourse?.id;
      if (courseId != null && (verdict.kind == SpeechVerdictKind.understood || verdict.kind == SpeechVerdictKind.notUnderstood)) {
        ref.read(speakingStatsProvider.notifier).recordCheck(courseId, understood: verdict.understood);
      }
      widget.onVerdict?.call(verdict);
    }
  }

  /// Keeps [take] for its pronunciation report (in memory only; the report listens to all the takes at once, at the
  /// end of the mission or of the redo). Only where a report can be made and the take belongs to a mission.
  Future<void> _keepForReport(RecordedTake take) async {
    final original = widget.check;
    final target = _target;
    final missionKey = original?.missionKey;
    if (widget.report == TakeReport.none || original == null || target == null || target.excerpt != null || missionKey == null) return;
    if (ref.read(pronunciationReporterProvider) == null) return;
    final wav = await _wavOf(take);
    if (!mounted || _take != take || wav == null || wav.length <= 44) return;
    final kept = KeptTake(
      phraseId: original.expressionId,
      referenceId: target.expressionId,
      wav: wav,
      peakLevelDb: take.peakLevelDb,
      at: ref.read(clockProvider)(),
    );
    if (widget.lesson case final lesson?) {
      lesson.keep(kept);
    } else {
      ref.read(missionTakesProvider.notifier).keep(reportKeyOf(missionKey, redo: widget.report == TakeReport.redo), kept);
    }
  }

  /// [take] as 16 kHz mono WAV (what listening models hear), or null when it cannot be decoded here.
  static Future<Uint8List?> _wavOf(RecordedTake take) async {
    try {
      // A stalled browser decoder must not keep an already checked answer
      // waiting forever for its optional mission report.
      return await take.wav().timeout(const Duration(seconds: 4));
    } catch (_) {
      return null;
    }
  }

  /// The server's verdict on [take], or null when it could not be checked (a helper returning the outcome; see [_open]).
  static Future<SpeechVerdict?> _assess(SpeechChecker checker, RecordedTake take, SpeechTarget target) async {
    try {
      return await checker.check(take, target);
    } catch (_) {
      return null;
    }
  }

  Future<void> _play() async {
    final take = _take;
    if (take == null) return;
    if (_playing) {
      take.stop();
      return;
    }
    unawaited(ref.read(speechServiceProvider).stop());
    setState(() => _playing = true);
    try {
      await take.play();
    } on ReplayException {
      if (mounted && _take == take) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.recordReplayFailed)));
    } finally {
      if (mounted && _take == take) setState(() => _playing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(takeRecorderFactoryProvider) == null) return const SizedBox.shrink();
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    final voice = ref.watch(lineVoiceNowProvider(widget.voiceLocale));
    final expressionId = widget.check?.expressionId;
    final hasVoice = expressionId == null ? (voice?.available ?? false) : (voice?.canSay(expressionId: expressionId) ?? false);
    final note = TextStyle(fontSize: 12.5, height: 1.35, color: colors.textMuted);
    final checker = _target == null ? null : ref.watch(speechCheckerProvider);
    final idleNote = checker == null ? l10n.recordStaysOnDevice : (checker.keepsRecordings ? l10n.recordCheckedKept : l10n.recordChecked);

    final recording = _state == _Take.recording;
    final recorded = _state == _Take.recorded;
    final retry = _state != _Take.idle && _state != _Take.starting && !recording;
    final label = recording
        ? l10n.recordStop
        : recorded
        ? l10n.recordAgain
        : retry
        ? l10n.recordTryAgain
        : hasVoice && widget.onContinueWithoutRecording != null
        ? l10n.recordAndCompare
        : l10n.recordYourself;
    final accent = ref.watch(appStateProvider.select((s) => s.accentFor(dark: Theme.of(context).brightness == Brightness.dark)));
    final action = _state == _Take.starting || _state == _Take.finishing
        ? null
        : recording
        ? _stop
        : _start;

    final (List<Widget> chips, String? message) = switch (_state) {
      _Take.idle || _Take.finishing || _Take.starting => (<Widget>[], idleNote),
      _Take.recording => (
        [
          ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LevelBars(level: _level, color: colors.error, idle: colors.border),
                const SizedBox(width: 8),
                Text(
                  _clock(Duration(milliseconds: _tenths * 100)),
                  style: note.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ),
          ),
        ],
        null,
      ),
      _Take.recorded => (
        [
          AudioChip(
            icon: _playing ? LucideIcons.square : LucideIcons.play,
            label: _playing ? l10n.recordStop : l10n.recordMyVoice,
            semanticsLabel: _playing ? l10n.recordStopPlayingSemantics : l10n.recordMyVoiceSemantics,
            onTap: _play,
          ),
        ],
        // A checked take shows the verdict instead; a failed check falls back to comparing by ear.
        _checking || _verdict != null
            ? null
            : _checkFailed
            ? (hasVoice ? '${l10n.recordCheckFailed} ${l10n.recordCompare(l10n.listen, l10n.recordMyVoice)}' : l10n.recordCheckFailed)
            : (hasVoice ? l10n.recordCompare(l10n.listen, l10n.recordMyVoice) : null),
      ),
      _Take.tooShort => (<Widget>[], l10n.recordTooShort),
      _Take.interrupted => (<Widget>[], l10n.recordInterrupted),
      _Take.silent => (<Widget>[], l10n.recordSilent),
      _Take.blocked => (
        <Widget>[],
        switch (ref.watch(browserKindProvider)) {
          BrowserKind.iosApp || BrowserKind.androidApp => l10n.recordBlockedApp,
          _ => l10n.recordBlocked,
        },
      ),
      _Take.noMicrophone => (<Widget>[], l10n.recordNoMicrophone),
      _Take.failed => (<Widget>[], l10n.recordFailed),
    };

    if (ref.watch(appStateProvider.select((s) => s.learner.adventure))) {
      final opening = _state == _Take.starting;
      final live = recording || opening || _state == _Take.finishing;
      final verdict = _verdict;
      final sided = widget.leading != null || widget.trailing != null;
      final compact = widget.onLocalTake != null && MediaQuery.sizeOf(context).height < 720;
      final hold = HoldButton(
        compact: compact,
        active: recording,
        local: checker == null,
        enabled: _state != _Take.finishing,
        // With a control on each side, every one of the three carries its name.
        showLabel: sided || !ref.watch(appStateProvider.select((s) => s.useLessonIcons)),
        quiet: sided,
        level: (_level + 55) / 50,
        opening: opening,
        finishing: _state == _Take.finishing,
        start: _start,
        release: _release,
        cancel: _cancelHold,
        elapsed: recording ? _clock(Duration(milliseconds: _tenths * 100)) : '',
      );
      // A side control keeps its place while a take is being recorded, so that the hold button does not move
      // under the finger; it cannot be pressed by the hand that is holding.
      Widget side(Widget? control) => SizedBox(
        width: 76,
        child: control == null
            ? null
            : Padding(
                padding: EdgeInsets.only(top: (HoldButton.roomOf(context, compact: compact) - HoldButton.beside) / 2),
                child: Visibility(visible: !live, maintainSize: true, maintainAnimation: true, maintainState: true, child: control),
              ),
      );
      // With the other ways to answer beside it, the hold button comes back as soon as a take was judged: saying the
      // line again is holding again, and no control has moved.
      final again = sided && recorded && _submitted && !_checking && _advance == null;
      final said = Text(
        verdict == null
            ? (_checkFailed
                  ? l10n.recordCheckFailed
                  : widget.check == null
                  ? l10n.journeySent
                  : l10n.speechUnverified)
            : verdict.understood
            ? l10n.verdictUnderstood
            : verdict.kind == SpeechVerdictKind.unsure
            ? l10n.verdictUnsure
            : l10n.verdictNotQuite,
        style: note.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: verdict?.understood == true
              ? colors.success
              : verdict?.kind == SpeechVerdictKind.notUnderstood
              // In the episode's answer row "one more try" is coral, as on Melo's verdict and the review grades.
              ? (again ? colors.error : colors.warning)
              : colors.textPrimary,
        ),
        textAlign: again ? TextAlign.start : TextAlign.center,
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (again)
            // One short block above the row: the take to listen to, the verdict, and under it what was heard.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(tooltip: l10n.recordMyVoiceSemantics, onPressed: _play, icon: Icon(_playing ? LucideIcons.square : LucideIcons.play, size: 18)),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(liveRegion: true, child: said),
                      if (verdict != null && (_attempts > 0 || verdict.heard != null))
                        Text(
                          [if (_attempts > 0) l10n.attemptNumber(_attempts, RecordTake.maxAttempts), if (verdict.heard case final heard?) l10n.verdictHeard(heard)].join(' · '),
                          style: note.copyWith(color: colors.textSecondary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (_checkFailed && checker != null) TextButton(onPressed: _submit, child: Text(l10n.recordResend)),
              ],
            ),
          if (!recorded || again) ...[
            if (sided)
              // Keyed: the verdict above comes and goes while this row is under the finger, and the button that
              // received the press must be the one that sees the release.
              Row(
                key: const ValueKey('answer-row'),
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  side(widget.leading),
                  Flexible(child: hold),
                  side(widget.trailing),
                ],
              )
            else
              hold,
            if (!again && !live && retry && message != null)
              Semantics(
                liveRegion: true,
                child: Text(message, style: note, textAlign: TextAlign.center),
              ),
            if (_state == _Take.blocked) const MicHelp(centered: true),
            if (!live && widget.onContinueWithoutRecording != null) TextButton(onPressed: widget.onContinueWithoutRecording, child: Text(l10n.journeyMode)),
          ] else if (!_submitted) ...[
            ReviewTakeBar(onPlay: _play, playing: _playing, onRestart: _discard, onSend: _submit, local: checker == null),
            Text(checker == null ? l10n.journeyRecordLocal : idleNote, style: note, textAlign: TextAlign.center),
          ] else if (_checking)
            const _Checking(centered: true)
          else if (_advance != null)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.attemptLimit,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w600),
              ),
            )
          else ...[
            if (verdict != null && _attempts > 0) Text(l10n.attemptNumber(_attempts, RecordTake.maxAttempts), style: note, textAlign: TextAlign.center),
            if (verdict?.heard case final heard?)
              Text(
                l10n.verdictHeard(heard),
                style: note.copyWith(color: colors.textSecondary),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(tooltip: l10n.recordMyVoiceSemantics, onPressed: _play, icon: Icon(_playing ? LucideIcons.square : LucideIcons.play, size: 18)),
                Flexible(child: Semantics(liveRegion: true, child: said)),
                if (_checkFailed && checker != null) ...[
                  IconButton(tooltip: l10n.journeyRestart, onPressed: _discard, icon: const Icon(LucideIcons.rotateCcw, size: 18)),
                  TextButton(onPressed: _submit, child: Text(l10n.recordResend)),
                ] else
                  TextButton(onPressed: _discard, child: Text(l10n.journeyRestart)),
              ],
            ),
          ],
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: widget.centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Semantics(
          label: recording
              ? l10n.recordStopSemantics
              : recorded
              ? l10n.recordAgainSemantics
              : label,
          button: true,
          enabled: action != null,
          onTap: action,
          excludeSemantics: true,
          child: TextButton(
            onPressed: action,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: recording ? colors.error : accent.primary,
                    boxShadow: [BoxShadow(color: accent.primary.withValues(alpha: 0.20), blurRadius: 18)],
                  ),
                  child: SizedBox.square(
                    dimension: 80,
                    child: Icon(
                      recording
                          ? LucideIcons.square
                          : retry
                          ? LucideIcons.rotateCcw
                          : LucideIcons.mic,
                      size: 32,
                      color: recording ? colors.background : accent.onPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: colors.textPrimary),
                ),
              ],
            ),
          ),
        ),
        if (chips.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: chips),
          ),
        if (widget.onContinueWithoutRecording != null && _state != _Take.starting && !recording)
          TextButton(onPressed: widget.onContinueWithoutRecording, child: Text(l10n.continueWithoutRecording)),
        // Announced when it changes: recording started, the take is ready, or why there is none.
        Semantics(
          liveRegion: true,
          label: _state == _Take.recording ? l10n.recordingNow : null,
          child: message == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(message, textAlign: widget.centered ? TextAlign.center : TextAlign.start, style: note),
                ),
        ),
        // Signed out on a course the server checks: say what an account adds, right where it would help.
        if (_state == _Take.recorded && _target != null && checker == null && _checkableWithAccount(ref))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: TextButton.icon(
              icon: const Icon(LucideIcons.sparkles, size: 16),
              label: Text(l10n.recordSignInToCheck, textAlign: widget.centered ? TextAlign.center : TextAlign.start),
              onPressed: () => context.push('/account'),
            ),
          ),
        // Blocked: the steps to allow it, on this device.
        if (_state == _Take.blocked)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: MicHelp(centered: widget.centered),
          ),
        if (_state == _Take.recorded && (_checking || _verdict != null))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Semantics(
              liveRegion: true,
              child: _checking ? _Checking(centered: widget.centered) : _VerdictPanel(verdict: _verdict!, centered: widget.centered),
            ),
          ),
      ],
    );
  }

  /// Signed out, on a course whose takes the server checks once signed in.
  static bool _checkableWithAccount(WidgetRef ref) {
    final account = ref.watch(accountProvider);
    final course = ref.watch(appStateProvider.select((s) => s.activeCourse));
    if (!account.available || account.user != null || course == null) return false;
    return ref.watch(serverOffersProvider(course.source)).asData?.value[course.track.id]?.spokenCheck ?? false;
  }

  static String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}

/// [speakingRequired] outside a build (nothing watched).
bool speakingRequiredNow(WidgetRef ref) => ref.read(takeRecorderFactoryProvider) != null && !ref.read(speakingPauseProvider.notifier).active;

/// Whether speaking steps ask for a take here: the device records and the learner has not paused them.
bool speakingRequired(WidgetRef ref) {
  ref.watch(speakingPauseProvider);
  return ref.watch(takeRecorderFactoryProvider) != null && !ref.read(speakingPauseProvider.notifier).active;
}

class ResumeRecordingButton extends ConsumerWidget {
  const ResumeRecordingButton({super.key, required this.missionKey});

  final String missionKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(takeRecorderFactoryProvider) == null) return const SizedBox.shrink();
    return TextButton.icon(
      icon: const Icon(LucideIcons.mic, size: 16),
      label: Text(context.l10n.useMicrophone),
      onPressed: () => ref.read(appStateProvider.notifier).setMissionQuiet(missionKey, false),
    );
  }
}

/// Under a speaking step's continue button while it waits for the line: what to do, and "Can't speak now".
class SpeakingHint extends ConsumerWidget {
  const SpeakingHint({super.key});

  /// Takes not understood so far.

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Text(
            l10n.speakToContinue,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: colors.textSecondary),
          ),
          TextButton(
            // The continue button comes alive at once (a snackbar here would cover it).
            onPressed: () => ref.read(speakingPauseProvider.notifier).pause(),
            child: Semantics(hint: l10n.speakCantNowDone, child: Text(l10n.speakCantNow)),
          ),
        ],
      ),
    );
  }
}

/// The browser the app runs in (for device-specific help); overridden in tests.
final browserKindProvider = Provider<BrowserKind>((ref) => currentBrowserKind());

/// "How to allow the microphone": a toggle that opens the steps for this device (iPhone/iPad Safari, Android Chrome,
/// a computer). The browser remembers a refusal per site, so the learner has to allow it there.
class MicHelp extends ConsumerStatefulWidget {
  const MicHelp({super.key, this.centered = false, this.initiallyOpen = false});

  final bool centered;
  final bool initiallyOpen;

  @override
  ConsumerState<MicHelp> createState() => _MicHelpState();
}

class _MicHelpState extends ConsumerState<MicHelp> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final colors = LangQuestColors.of(context);
    final accent = appState.accentFor(dark: Theme.of(context).brightness == Brightness.dark);
    final l10n = context.l10n;
    final steps = switch (ref.watch(browserKindProvider)) {
      BrowserKind.iosApp => [l10n.micHelpAppIos],
      BrowserKind.androidApp => [l10n.micHelpAppAndroid],
      BrowserKind.iosSafari => [l10n.micHelpIos],
      BrowserKind.android => [l10n.micHelpAndroid],
      BrowserKind.desktop => [l10n.micHelpDesktop],
      BrowserKind.other => [l10n.micHelpIos, l10n.micHelpAndroid, l10n.micHelpDesktop],
    };
    return Column(
      crossAxisAlignment: widget.centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          button: true,
          expanded: _open,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.micOff, size: 16, color: accent.primaryText),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.micHelpTitle,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: accent.primaryText),
                    ),
                  ),
                  Icon(_open ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 16, color: accent.primaryText),
                ],
              ),
            ),
          ),
        ),
        if (_open)
          for (final step in steps)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                step,
                textAlign: widget.centered ? TextAlign.center : TextAlign.start,
                style: TextStyle(fontSize: 13, height: 1.4, color: colors.textSecondary),
              ),
            ),
      ],
    );
  }
}

/// The microphone's level while recording, as five bars (decorative: the Stop button says what is happening).
class _LevelBars extends StatelessWidget {
  const _LevelBars({required this.level, required this.color, required this.idle});

  final double level;
  final Color color;
  final Color idle;

  @override
  Widget build(BuildContext context) {
    // −60 dBFS (room noise) to −10 dBFS (a loud voice close to the microphone).
    final amount = ((level + 60) / 50).clamp(0.0, 1.0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 5; i++)
          Container(
            width: 4,
            height: 6.0 + i * 3,
            margin: const EdgeInsets.only(right: 3),
            decoration: BoxDecoration(color: amount > i / 5 ? color : idle, borderRadius: BorderRadius.circular(2)),
          ),
      ],
    );
  }
}

/// The server is listening to the take.
class _Checking extends ConsumerWidget {
  const _Checking({required this.centered});

  final bool centered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: centered ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: colors.textMuted)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(context.l10n.recordChecking, style: TextStyle(fontSize: 13, color: colors.textSecondary)),
        ),
      ],
    );
  }
}

/// The colour (and its soft fill) and the name of a pronunciation band.
({Color tone, Color soft, String label}) pronunciationBandLook(LangQuestColors colors, AppLocalizations l10n, PronunciationBand band) => switch (band) {
  PronunciationBand.nativeLike => (tone: colors.success, soft: colors.successSoft, label: l10n.pronunciationNativeLike),
  PronunciationBand.clearAccent => (tone: colors.info, soft: colors.infoSoft, label: l10n.pronunciationClearAccent),
  PronunciationBand.hardToUnderstand => (tone: colors.warning, soft: colors.warningSoft, label: l10n.pronunciationHard),
  PronunciationBand.noSpeech => (tone: colors.textMuted, soft: colors.surface, label: l10n.reportNoSpeech),
  PronunciationBand.offTarget => (tone: colors.error, soft: colors.errorSoft, label: l10n.pronunciationOffTarget),
};

/// How a phrase sounded in a pronunciation report: the score and its band, each word of the phrase coloured by how it
/// sounded (with its tip), the one thing to practise, what was heard next to what was expected (IPA), and (unless the
/// report says it once for all) a plain note that this is an AI's estimate that does not count as progress.
class PronunciationPanel extends ConsumerWidget {
  const PronunciationPanel({super.key, required this.feedback, this.centered = false, this.showNote = true});

  final PronunciationFeedback feedback;
  final bool centered;
  final bool showNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    if (feedback.band == PronunciationBand.noSpeech) {
      return Text(l10n.pronunciationNoSpeech, style: TextStyle(fontSize: 13, color: colors.textMuted));
    }
    final (:tone, :soft, label: band) = pronunciationBandLook(colors, l10n, feedback.band);
    (Color, String) sound(WordSound s) => switch (s) {
      WordSound.good => (colors.success, l10n.pronunciationWordGood),
      WordSound.unclear => (colors.warning, l10n.pronunciationWordUnclear),
      WordSound.mispronounced => (colors.error, l10n.pronunciationWordToWork),
      WordSound.missing => (colors.textMuted, l10n.pronunciationWordMissing),
    };
    final score = feedback.score;
    final tips = [
      for (final w in feedback.words)
        if (w.sound != WordSound.good && w.tip != null) w,
    ];
    final panel = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (score != null)
                Semantics(
                  container: true,
                  label: '${l10n.pronunciationScore(score)}, $band',
                  excludeSemantics: true,
                  child: SizedBox.square(
                    dimension: 46,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(value: score / 100, strokeWidth: 4, color: tone, backgroundColor: tone.withValues(alpha: 0.18)),
                        Text(
                          '$score',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: colors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                ).withMotion(context, (a) => a.scale(begin: const Offset(0.6, 0.6), duration: 360.ms, curve: Curves.easeOutBack)),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Text(
                        band,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: colors.textPrimary),
                      ),
                    ),
                    if (feedback.summary.isNotEmpty) Text(feedback.summary, style: TextStyle(fontSize: 13, height: 1.35, color: colors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          if (feedback.words.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final w in feedback.words)
                  Semantics(
                    container: true,
                    label: l10n.pronunciationWordLabel(w.word, sound(w.sound).$2),
                    excludeSemantics: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: sound(w.sound).$1.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: sound(w.sound).$1.withValues(alpha: 0.7)),
                      ),
                      child: Text(
                        w.word,
                        textDirection: Bidi.detectRtlDirectionality(w.word) ? TextDirection.rtl : TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                          decoration: w.sound == WordSound.missing ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          for (final w in tips)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${w.word} · ',
                      style: TextStyle(fontWeight: FontWeight.w800, color: sound(w.sound).$1),
                    ),
                    TextSpan(text: w.tip),
                  ],
                ),
                style: TextStyle(fontSize: 13, height: 1.35, color: colors.textSecondary),
              ),
            ),
          if (feedback.tip.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.lightbulb, size: 16, color: colors.amberText),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    feedback.tip,
                    style: TextStyle(fontSize: 13.5, height: 1.35, fontWeight: FontWeight.w600, color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ],
          if (feedback.heardIpa.isNotEmpty && feedback.targetIpa.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(l10n.pronunciationSounds(_ipa(feedback.heardIpa), _ipa(feedback.targetIpa)), style: TextStyle(fontSize: 12, color: colors.textMuted)),
          ],
          if (showNote) ...[const SizedBox(height: 6), Text(l10n.pronunciationNote, style: TextStyle(fontSize: 11.5, height: 1.35, color: colors.textMuted))],
        ],
      ),
    );
    return Align(
      alignment: centered ? Alignment.center : AlignmentDirectional.centerStart,
      child: panel.withMotion(context, (a) => a.fadeIn(duration: 200.ms).slideY(begin: 0.15, duration: 220.ms)),
    );
  }

  /// IPA without the slashes or brackets a model may already have put around it.
  static String _ipa(String ipa) => ipa.replaceAll(RegExp(r'^[\s/\[]+|[\s/\]]+$'), '');
}

/// The server's verdict on the take: understood, not quite (with what it heard), or unsure. About meaning only.
class _VerdictPanel extends ConsumerWidget {
  const _VerdictPanel({required this.verdict, required this.centered});

  final SpeechVerdict verdict;
  final bool centered;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    final (IconData icon, Color tone, Color soft, String title, String? body) = switch (verdict.kind) {
      SpeechVerdictKind.understood => (LucideIcons.circleCheck, colors.success, colors.successSoft, l10n.verdictUnderstood, null),
      SpeechVerdictKind.notUnderstood => (LucideIcons.circleAlert, colors.warning, colors.warningSoft, l10n.verdictNotQuite, l10n.verdictNotQuiteHint),
      SpeechVerdictKind.unsure ||
      SpeechVerdictKind.noSpeech => (LucideIcons.circleHelp, colors.info, colors.infoSoft, l10n.verdictUnsure, l10n.verdictUnsureHint),
    };
    final heard = verdict.heard;
    final panel = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: tone).withMotion(
            context,
            (a) => verdict.understood ? a.scale(begin: const Offset(0.4, 0.4), duration: 380.ms, curve: Curves.elasticOut) : a.shake(hz: 3, duration: 380.ms),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: colors.textPrimary),
                ),
                if (heard != null) ...[
                  const SizedBox(height: 2),
                  Text(l10n.verdictHeard(heard), style: TextStyle(fontSize: 13, height: 1.35, color: colors.textSecondary)),
                ],
                if (body != null) ...[const SizedBox(height: 2), Text(body, style: TextStyle(fontSize: 12.5, height: 1.35, color: colors.textMuted))],
              ],
            ),
          ),
        ],
      ),
    );
    return Align(
      alignment: centered ? Alignment.center : AlignmentDirectional.centerStart,
      child: panel.withMotion(context, (a) => a.fadeIn(duration: 200.ms).slideY(begin: 0.15, duration: 220.ms)),
    );
  }
}
