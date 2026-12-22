import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../navigation/nav.dart';
import '../../core/audio/clip_player.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/backend/narrator.dart';
import '../../core/backend/pronunciation_report.dart';
import '../../core/backend/server_voice.dart';
import '../../core/backend/speech_check.dart';
import '../../core/layout/motion.dart';
import '../../core/content/content_bundle.dart';
import '../../core/content/content_models.dart';
import '../../core/learning/srs.dart';
import '../../core/services/app_state.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/accents.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../adventure/beginner_lesson.dart';
import '../adventure/practised_phrases.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';

/// Spaced review (§3.5): the phrases the learner used in missions come back when the scheduler says they are about
/// to be forgotten. Production recall: the meaning is shown, the learner says the phrase out loud, then reveals it
/// and rates how it went (Again / Hard / Good / Easy). Signed in on a course the server can check, the spoken phrase
/// is checked: the answer is revealed with the verdict and a suggested rating (Good when understood, Again when not),
/// which the learner still chooses. The queue is fixed when the screen opens; a card rated "again" comes back in a
/// later sitting.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  late final List<String> _queue;
  int _position = 0;
  bool _revealed = false;

  /// The server's verdict on the spoken phrase of the current card, and the rating it suggests.
  SpeechVerdict? _verdict;
  ReviewRating? _suggested;
  late final SpeechService _speech;

  /// Plays the short beginner phrases, whose recordings live in the app bundle (the course's voice has none).
  late final ClipPlayer? _clips;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider)();
    final appState = ref.read(appStateProvider);
    final course = appState.activeCourse;
    final content = ref.read(appStateProvider).content;
    final excerpts = ref.read(beginnerExcerptsProvider);
    // A card whose phrase is no longer in the course content (content update) is skipped, not shown blank.
    _queue = [
      if (course != null)
        for (final c in appState.dueCards(now))
          if (_lookup(content, course, c.id, excerpts) != null) c.id,
    ];
    _speech = ref.read(speechServiceProvider);
    _clips = ref.read(clipPlayerFactoryProvider)?.call();
    if (_clips case final clips?) _speech.addStopListener(clips.stop);
    WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
  }

  @override
  void dispose() {
    _speech.stop();
    if (_clips case final clips?) {
      _speech.removeStopListener(clips.stop);
      clips.dispose();
    }
    super.dispose();
  }

  _ReviewItem? get _current {
    final course = ref.read(appStateProvider).activeCourse;
    if (course == null || _position >= _queue.length) return null;
    return _lookup(ref.read(appStateProvider).content, course, _queue[_position], ref.read(beginnerExcerptsProvider));
  }

  /// The card's question read aloud ("How do you say “…”?"), when exercises are read aloud or the learner asks.
  Future<void> _announce({bool asked = false}) async {
    await narrationReady(ref);
    if (!mounted) return;
    final current = _current;
    final read = readAloudFor(ref, asked: asked);
    if (current == null || read == null || !mounted) return;
    read.narrator.say(read.words.missionHowDoYouSay(current.plan.promptMeaningOf(current.expression)));
  }

  /// The answer, once shown, said in the course's voice (when exercises are read aloud).
  Future<void> _sayAnswer() async {
    final current = _current;
    final course = ref.read(appStateProvider).activeCourse;
    if (current == null || course == null || !ref.read(appStateProvider).learner.readAloud) return;
    ref.read(narratorProvider)?.stop();
    if (BeginnerLesson.assetOf(current.expression) case final file?) {
      await _clips?.play(bundledClipUrl(file), rate: .88);
      return;
    }
    final voice = await ref.read(lineVoiceProvider(course.track.voiceLocale).future);
    if (!mounted || !_revealed || !voice.canSay(expressionId: current.expression.id)) return;
    await voice.say(text: current.expression.text, expressionId: current.expression.id);
  }

  void _reveal() {
    setState(() => _revealed = true);
    _sayAnswer();
  }

  void _rate(ReviewRating rating) {
    _speech.stop();
    ref.read(appStateProvider.notifier).reviewCard(_queue[_position], rating);
    setState(() {
      _position++;
      _revealed = false;
      _verdict = null;
      _suggested = null;
    });
    _announce();
  }

  /// A checked spoken answer reveals the phrase, with the rating its verdict suggests.
  void _onVerdict(SpeechVerdict verdict) {
    final suggested = switch (verdict.kind) {
      SpeechVerdictKind.understood => ReviewRating.good,
      SpeechVerdictKind.notUnderstood => ReviewRating.again,
      _ => null,
    };
    if (suggested == null) return;
    setState(() {
      _verdict = verdict;
      _suggested = suggested;
      _revealed = true;
    });
    _sayAnswer();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final course = appState.activeCourse;
    final content = ref.watch(appStateProvider.select((s) => s.content));
    final remaining = _queue.length - _position;
    final current = remaining > 0 && course != null ? _lookup(content, course, _queue[_position], ref.watch(beginnerExcerptsProvider)) : null;
    final clip = current == null ? null : BeginnerLesson.assetOf(current.expression);
    if (clip != null) {
      prepareClip(_clips, bundledClipUrl(clip));
    } else if (current != null) {
      ref.watch(lineVoiceNowProvider(course?.track.voiceLocale))?.prepareRecording(current.expression.id);
    }
    final checkable = ref.watch(speechCheckerProvider) != null && ref.watch(takeRecorderFactoryProvider) != null;

    final verdict = _verdict;
    final melo = !_revealed ? MeloState.curious : (verdict != null && !verdict.understood ? MeloState.thinking : MeloState.happy);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            LearnTopBar(
              title: remaining > 0 ? '${l10n.reviewTitle} · ${l10n.reviewLeft(remaining)}' : l10n.reviewTitle,
              step: _position,
              total: _queue.length,
              fraction: _queue.isEmpty ? 1.0 : _position / _queue.length,
              onClose: () => context.popOrHome(),
            ),
            Expanded(
              child: current == null || course == null
                  ? _doneView()
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              child: SingleChildScrollView(
                                key: ValueKey('${_queue[_position]}-$_revealed'),
                                padding: const EdgeInsets.only(top: 12, bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Center(
                                      child: MeloWidget(state: melo, courseTrackId: appState.activeTrackId, size: 72),
                                    ),
                                    const SizedBox(height: 12),
                                    // The flashcard: the meaning to say, then (revealed) the phrase in the course's language.
                                    SurfaceCard(
                                      lift: 2,
                                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(child: Text(l10n.reviewHowDoYouSay.toUpperCase(), style: eyebrowStyle(colors.accentText))),
                                              if (!_revealed) ReadAloudButton(onPressed: () => _announce(asked: true)),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(current.plan.promptMeaningOf(current.expression), style: displayStyle(size: 25, color: colors.textPrimary)),
                                          if (!_revealed) ...[
                                            const SizedBox(height: 14),
                                            Text(
                                              checkable ? l10n.reviewSayItChecked : l10n.reviewSayThenShow,
                                              style: TextStyle(fontSize: 14.5, height: 1.4, color: colors.textSecondary),
                                            ),
                                            if (checkable) ...[
                                              const SizedBox(height: 16),
                                              RecordTake(
                                                key: ValueKey('review-take-${_queue[_position]}'),
                                                voiceLocale: course.track.voiceLocale,
                                                centered: true,
                                                // A short phrase is checked against itself, never the longer line it was cut from.
                                                check: clip != null
                                                    ? lessonTarget(current.expression, current.plan.mission, content)
                                                    : _targetOf(current.expression.id),
                                                onVerdict: _onVerdict,
                                                // Review mixes missions: its takes belong to no mission's report.
                                                report: TakeReport.none,
                                              ),
                                            ],
                                          ] else ...[
                                            const SizedBox(height: 16),
                                            Divider(color: colors.border, height: 1),
                                            const SizedBox(height: 16),
                                            if (verdict != null)
                                              Container(
                                                margin: const EdgeInsets.only(bottom: 14),
                                                padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                                                decoration: BoxDecoration(
                                                  color: verdict.understood ? colors.successSoft : colors.warningSoft,
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      verdict.understood ? LucideIcons.circleCheck : LucideIcons.circleAlert,
                                                      size: 18,
                                                      color: verdict.understood ? colors.success : colors.warning,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        verdict.heard == null
                                                            ? (verdict.understood ? l10n.verdictUnderstood : l10n.verdictNotQuite)
                                                            : '${verdict.understood ? l10n.verdictUnderstood : l10n.verdictNotQuite} · ${l10n.verdictHeard(verdict.heard!)}',
                                                        style: TextStyle(
                                                          fontSize: 13.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: verdict.understood ? colors.success : colors.warning,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            TargetText(expression: current.expression, track: course.track, fontSize: 28),
                                            const SizedBox(height: 14),
                                            if (clip != null && _clips != null)
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  AudioChip(
                                                    icon: LucideIcons.volume2,
                                                    label: l10n.listen,
                                                    onTap: () => _clips.play(bundledClipUrl(clip), rate: .88),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  AudioChip(
                                                    icon: LucideIcons.turtle,
                                                    label: l10n.listenSlowly,
                                                    iconOnly: appState.useLessonIcons,
                                                    semanticsLabel: l10n.listenSlowlySemantics,
                                                    onTap: () => _clips.play(bundledClipUrl(clip), rate: .55),
                                                  ),
                                                ],
                                              )
                                            else
                                              ListenButtons(
                                                text: current.expression.text,
                                                expressionId: current.expression.id,
                                                locale: course.track.voiceLocale,
                                              ),
                                            if (current.plan.noteOf(current.expression) case final note?) ...[
                                              const SizedBox(height: 14),
                                              Container(
                                                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                                                decoration: BoxDecoration(color: colors.surfaceMuted, borderRadius: BorderRadius.circular(14)),
                                                child: Row(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Padding(
                                                      padding: const EdgeInsets.only(top: 1),
                                                      child: Icon(LucideIcons.lightbulb, size: 16, color: colors.textMuted),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(note, style: TextStyle(fontSize: 13.5, height: 1.4, color: colors.textSecondary)),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (!_revealed)
                            LearnPrimaryButton(label: l10n.reviewShowAnswer, icon: LucideIcons.eye, onPressed: _reveal)
                          else
                            Row(
                              children: [
                                for (final (rating, label, fill, ink) in [
                                  (ReviewRating.again, l10n.reviewAgain, colors.errorFill, colors.error),
                                  (ReviewRating.hard, l10n.reviewHard, colors.amber, colors.amberText),
                                  (ReviewRating.good, l10n.reviewGood, colors.successFill, colors.success),
                                  (ReviewRating.easy, l10n.reviewEasy, colors.cyan, colors.cyanText),
                                ])
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      // The rating the server's verdict suggests is filled; the learner still chooses.
                                      child: _RateButton(
                                        label: label,
                                        semanticsLabel: rating == _suggested ? '$label, ${l10n.reviewSuggested}' : label,
                                        fill: fill,
                                        ink: ink,
                                        suggested: rating == _suggested,
                                        onTap: () => _rate(rating),
                                      ),
                                    ),
                                  ),
                              ],
                            ).withMotion(context, (a) => a.fadeIn(duration: 200.ms)),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _doneView() {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final hasCards = appState.progress.cards.isNotEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MeloWidget(state: hasCards ? MeloState.celebrate : MeloState.curious, courseTrackId: appState.activeTrackId, size: 100),
            const SizedBox(height: 20),
            Text(
              hasCards ? l10n.reviewAllDone : l10n.reviewEmpty,
              textAlign: TextAlign.center,
              style: displayStyle(size: 22, color: colors.textPrimary),
            ),
            const SizedBox(height: 28),
            LearnPrimaryButton(label: l10n.backHome, icon: LucideIcons.house, onPressed: () => context.go('/')),
          ],
        ),
      ),
    );
  }
}

/// A rating: a tactile button in its colour, white with a coloured edge, or filled when the server's verdict suggests it.
class _RateButton extends StatefulWidget {
  const _RateButton({required this.label, required this.semanticsLabel, required this.fill, required this.ink, required this.suggested, required this.onTap});

  final String label;
  final String semanticsLabel;
  final Color fill;
  final Color ink;
  final bool suggested;
  final VoidCallback onTap;

  @override
  State<_RateButton> createState() => _RateButtonState();
}

class _RateButtonState extends State<_RateButton> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    const depth = 4.0;
    final face = widget.suggested ? widget.fill : colors.surface;
    final ink = widget.suggested ? CourseAccent.readableOn(widget.fill) : widget.ink;
    final edge = widget.suggested ? CourseAccent.edgeOf(widget.fill) : widget.fill.withValues(alpha: 0.6);
    final down = _down && !context.reduceMotion;
    return Semantics(
      container: true,
      button: true,
      label: widget.semanticsLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapCancel: () => _set(false),
        onTapUp: (_) => _set(false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: SizedBox(
          height: 56,
          child: AnimatedContainer(
            duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 100),
            margin: EdgeInsets.only(top: down ? depth - 1 : 0, bottom: down ? 1 : depth),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: face,
              borderRadius: BorderRadius.circular(Radii.control),
              border: Border.all(color: widget.suggested ? face : widget.fill, width: 2),
              boxShadow: [BoxShadow(color: edge, offset: Offset(0, down ? 1 : depth))],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewItem {
  final Expression expression;
  final MissionLearnPlan plan;
  const _ReviewItem(this.expression, this.plan);
}

/// Find a card's expression (ids are `<chapter>:<mission>:<expression>`) with the plan that gives its meaning. The
/// short phrases of the beginner lessons ([excerpts], ids `beginner/…`) are lines of no mission: they come with the
/// plan of the lesson that teaches them.
_ReviewItem? _lookup(ContentBundle content, Course course, String expressionId, Map<String, LessonPhrase> excerpts) {
  if (excerpts[expressionId] case final phrase?) return _ReviewItem(phrase.line, phrase.plan);
  final parts = expressionId.split(':');
  if (parts.length != 3) return null;
  final mission = content.mission(parts[1]);
  if (mission == null || course.indexOfMission(mission.key) < 0) return null;
  for (final e in mission.expressions) {
    if (e.id == expressionId) {
      return _ReviewItem(e, buildLearnPlan(mission: mission, track: course.track, source: course.source, character: content.characterOf(mission)));
    }
  }
  return null;
}

/// The phrase a review card's take should say, and the mission it comes from (ids are `<chapter>:<mission>:<expr>`).
SpeechTarget _targetOf(String expressionId) {
  final parts = expressionId.split(':');
  return SpeechTarget(expressionId: expressionId, chapterKey: parts.isNotEmpty ? parts[0] : null, missionKey: parts.length > 1 ? parts[1] : null);
}
