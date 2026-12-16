import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/clip_player.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/backend/ai_rest.dart';
import '../../core/backend/pronunciation_report.dart';
import '../../core/backend/server_voice.dart';
import '../../core/backend/speech_check.dart';
import '../../core/content/content_bundle.dart';
import '../../core/content/content_models.dart';
import '../../core/services/app_state.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../learn/pronunciation_report_screen.dart';
import '../learn/record_take.dart';
import 'beginner_lesson.dart';
import 'episode.dart';
import 'story_widgets.dart';

/// Resolve saved ids using this course's current wording and display settings.
/// Includes both café paths and the short greeting used across first missions.
Map<String, Expression> _phrases(Course course, MissionLearnPlan plan, SpokenLesson mode) {
  final lines = <Expression>[...plan.mission.expressions];
  if (mode == SpokenLesson.basics || mode == SpokenLesson.episode) {
    for (final step in BeginnerLesson.foundations(course)?.steps ?? const <BeginnerStep>[]) {
      lines.add(step.model);
    }
  }
  if (mode == SpokenLesson.guided || mode == SpokenLesson.episode) {
    for (final tea in [false, true]) {
      for (final step in BeginnerLesson.of(plan, tea: tea)?.steps ?? const <BeginnerStep>[]) {
        lines.add(step.model);
      }
    }
  }
  if (mode == SpokenLesson.recall) {
    lines.addAll(course.missions.expand((mission) => mission.expressions));
  } else if (mode != SpokenLesson.audio) {
    for (final turn in Episode.of(plan)?.turns ?? const <EpisodeTurn>[]) {
      lines.addAll(turn.replies);
    }
  }
  return {for (final line in lines) line.id: line};
}

String _title(AppLocalizations l, MissionLearnPlan plan, SpokenLesson mode) => switch (mode) {
  SpokenLesson.basics => l.firstBasicsTitle,
  SpokenLesson.recall => l.audioMixRecallTitle,
  SpokenLesson.audio => '${l.tabListen} · ${storyTitle(l, plan.mission, plan.source)}',
  _ => storyTitle(l, plan.mission, plan.source),
};

void _open(BuildContext context, LessonReview result) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: paperOf(context),
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .92, maxWidth: 540),
    builder: (_) => _LessonSheet(result),
  );
}

class MissionReviewLink extends StatelessWidget {
  const MissionReviewLink(this.result, {super.key});
  final LessonReview result;

  @override
  Widget build(BuildContext context) {
    final label = context.l10n.speechReview;
    return TextButton.icon(
      onPressed: () => _open(context, result),
      icon: const Icon(LucideIcons.audioLines, size: 18),
      style: TextButton.styleFrom(foregroundColor: accentOf(context)),
      label: Text(result.checked > 0 ? '$label · ${result.understood}/${result.checked}' : label),
    );
  }
}

class LessonReviewCard extends ConsumerWidget {
  const LessonReviewCard(this.result, {super.key});
  final LessonReview result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final app = ref.watch(appStateProvider);
    final course = app.activeCourse;
    final plan = ref.watch(learnPlanProvider(result.mission));
    if (course?.id != result.course || plan == null) return const SizedBox.shrink();
    final report = ref.watch(missionReportsProvider.select((m) => m[result.key]));
    final status = ref.watch(reportRequestsProvider.select((m) => m[result.key]));
    final weak = result.lines.where((line) => line.practise).firstOrNull;
    final line = weak == null ? null : _phrases(course!, plan, result.mode)[weak.id];
    final text = line != null && app.scriptDisplay.latinLeads ? line.romanization ?? line.text : line?.text;
    final title = _title(l, plan, result.mode);
    final count = result.checked > 0 ? '${result.understood}/${result.checked}' : '—';
    final hint =
        report?.focus.firstOrNull?.title ??
        (text != null
            ? '${l.reportToWork} · $text'
            : status == ReportStatus.listening
            ? l.speechCheckLater
            : status != null
            ? l.reportRetry
            : result.checked == 0
            ? l.speechUnverified
            : '${l.speechChecks} · $count');
    final accent = accentOf(context);
    return Semantics(
      button: true,
      child: Material(
        color: lilacOf(context),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _open(context, result),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(
              children: [
                if (report?.score != null) ScoreRing(score: report!.score, band: report.band, size: 45) else Icon(LucideIcons.audioLines, color: accent, size: 23),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: displayStyle(size: 17, color: accent),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${DateFormat('dd/MM · HH:mm').format(result.at.toLocal())} · $hint',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: inkOf(context), fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronRight, size: 18, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LessonHistoryList extends StatelessWidget {
  const LessonHistoryList(this.history, {super.key});
  final List<LessonReview> history;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 16),
      Text(context.l10n.speechHistory, style: displayStyle(size: 20, color: inkOf(context))),
      const SizedBox(height: 9),
      LessonReviewCard(history.first),
      if (history.length > 1)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(context.l10n.speechEarlier),
          children: [for (final item in history.skip(1)) Padding(padding: const EdgeInsets.only(bottom: 7), child: LessonReviewCard(item))],
        ),
    ],
  );
}

class _LessonSheet extends ConsumerStatefulWidget {
  const _LessonSheet(this.result);
  final LessonReview result;
  @override
  ConsumerState<_LessonSheet> createState() => _LessonSheetState();
}

class _LessonSheetState extends ConsumerState<_LessonSheet> {
  String? _practice;
  late final ClipPlayer? _player;
  late final SpeechService _speech;
  @override
  void initState() {
    super.initState();
    _practice = widget.result.lines.where((line) => line.deferred).firstOrNull?.id;
    _player = ref.read(clipPlayerFactoryProvider)?.call();
    _speech = ref.read(speechServiceProvider);
    if (_player case final player?) _speech.addStopListener(player.stop);
  }

  @override
  void dispose() {
    _speech.stop();
    if (_player case final player?) {
      _speech.removeStopListener(player.stop);
      player.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final app = ref.watch(appStateProvider);
    final course = app.activeCourse;
    final plan = ref.watch(learnPlanProvider(result.mission));
    if (course == null || result.course != course.id || plan == null) return const MissionUnavailable();
    final words = _phrases(course, plan, result.mode);
    final voice = ref.watch(lineVoiceProvider(plan.voiceLocale)).asData?.value;
    final status = ref.watch(reportRequestsProvider.select((s) => s[result.key]));
    final takes = ref.watch(missionTakesProvider.select((s) => s[result.key]?.length ?? 0));
    final report = ref.watch(missionReportsProvider.select((s) => s[result.key]));
    final resting = status == ReportStatus.resting && (ref.watch(aiRestProvider)?.isAfter(DateTime.now()) ?? false);
    final l = context.l10n;
    final ink = inkOf(context), muted = mutedOf(context), accent = accentOf(context);
    final title = _title(l, plan, result.mode);
    final weak = {
      ...?report?.phrasesToRework,
      for (final line in result.lines)
        if (line.practise) line.id,
    };
    final labels = TextStyle(fontSize: 14, height: 1.38, color: muted);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 15, bottom: 6),
      child: Text(text, style: displayStyle(size: 19, color: ink)),
    );

    Widget row(LineCheck check, Expression line) {
      final entry = report?.lineOf(line.id);
      final file = BeginnerLesson.assetOf(line);
      if (file != null) {
        prepareClip(_player, bundledClipUrl(file));
      } else {
        voice?.prepareRecording(line.id);
      }
      final audible = file != null ? _player != null : !line.id.startsWith('visit/') && (voice?.canSay(expressionId: line.id) ?? false);
      final missing = spokenWords(line.text).split(' ');
      final focus = [for (final index in check.focus) ?missing.elementAtOrNull(index)];
      final heard = check.understood
          ? (check.retried ? l.speechCorrected : l.verdictUnderstood)
          : check.kind == SpeechVerdictKind.unsure
          ? l.verdictUnsure
          : check.judged
          ? l.verdictNotQuite
          : l.speechUnverified;
      return Padding(
        padding: const EdgeInsets.only(top: 9),
        child: StoryCard(
          padding: 13,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TargetText(expression: line, track: plan.track, fontSize: 20),
                  ),
                  if (audible)
                    IconButton(
                      tooltip: l.speechListenAgain,
                      icon: Icon(LucideIcons.volume2, color: accent),
                      onPressed: () {
                        _speech.stop();
                        if (file != null) {
                          _player?.play(bundledClipUrl(file), rate: .55);
                        } else {
                          voice?.say(text: line.text, expressionId: line.id, slow: true);
                        }
                      },
                    ),
                  if (ref.watch(takeRecorderFactoryProvider) != null)
                    IconButton(
                      tooltip: l.speechDetails,
                      icon: Icon(_practice == line.id ? LucideIcons.chevronUp : LucideIcons.mic, color: accent),
                      onPressed: () => setState(() => _practice = _practice == line.id ? null : line.id),
                    ),
                ],
              ),
              Text(plan.shortMeaningOf(line), style: labels),
              const SizedBox(height: 5),
              Text(
                heard,
                style: TextStyle(fontWeight: FontWeight.w700, color: check.understood ? (nightOf(context) ? const Color(0xff68ddc0) : const Color(0xff08725d)) : accent),
              ),
              if (report != null && entry == null && check.judged) Text(l.speechUngraded, style: labels),
              if (focus.isNotEmpty && focus.length < missing.length)
                Text(
                  '${l.speechWeakWord} · ${focus.join(' ')}',
                  style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                ),
              if (entry != null) ...[const SizedBox(height: 8), PronunciationPanel(feedback: entry.feedback, showNote: false)],
              if (check.deferred) Text(l.practicePrompt, style: labels),
              if (_practice == line.id)
                RecordTake(
                  key: ValueKey('retry-${line.id}'),
                  centered: true,
                  onRecordStart: _speech.stop,
                  voiceLocale: plan.voiceLocale,
                  check: lessonTarget(line, plan.mission, app.content),
                  report: TakeReport.none,
                ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l.speechReview, style: displayStyle(size: 23, color: ink)),
                ),
                IconButton(onPressed: () => Navigator.of(context).pop(), tooltip: l.close, icon: const Icon(LucideIcons.x)),
              ],
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  Text(title, style: labels),
                  const SizedBox(height: 12),
                  if (result.checked > 0)
                    Text('${l.speechChecks} · ${result.understood}/${result.checked}', style: displayStyle(size: 18, color: accent))
                  else if (result.lines.every((line) => line.kind == null))
                    Text(l.speechNoAssess, style: labels),
                  if (status == ReportStatus.listening) ...[
                    const LinearProgressIndicator(),
                    Text(l.reportListening(takes), style: labels),
                  ] else if (status != null) ...[
                    Text(resting ? l.speechRest : l.reportFailed, style: labels),
                    if (!resting && takes > 0)
                      TextButton(
                        onPressed: () =>
                            ref.read(reportRequestsProvider.notifier).request(chapterKey: plan.mission.chapterKey, missionKey: plan.mission.key, storageKey: result.key),
                        child: Text(l.reportRetry),
                      ),
                  ] else if (report != null) ...[
                    heading(l.reportTitle),
                    Row(
                      children: [
                        ScoreRing(score: report.score, band: report.band, size: 60),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(report.summary.isNotEmpty ? report.summary : pronunciationBandLook(ref.watch(appStateProvider).colors, l, report.band).label, style: labels),
                        ),
                      ],
                    ),
                    if (report.strengths.isNotEmpty) heading(l.reportWentWell),
                    for (final s in report.strengths) Text(s, style: labels),
                  ],
                  if (weak.isNotEmpty || (report?.focus.isNotEmpty ?? false)) ...[
                    heading(l.reportToWork),
                    for (final item in report?.focus ?? const <ReportFocus>[]) ...[
                      Text(
                        item.title,
                        style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                      ),
                      Text(item.tip, style: labels),
                    ],
                  ],
                  for (final line in result.lines)
                    if (weak.contains(line.id) && words.containsKey(line.id)) row(line, words[line.id]!),
                  if (result.lines.any((line) => !weak.contains(line.id))) heading(l.reportPhrases),
                  for (final line in result.lines)
                    if (!weak.contains(line.id) && words.containsKey(line.id)) row(line, words[line.id]!),
                  const SizedBox(height: 12),
                  if (result.lines.any((line) => line.id.startsWith('beginner/') || line.id.startsWith('visit/'))) Text(l.speechMatchNote, style: labels),
                  if (report != null) Text(l.reportNote, style: labels),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
