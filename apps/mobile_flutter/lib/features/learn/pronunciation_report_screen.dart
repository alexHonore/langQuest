import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/backend/ai_rest.dart';
import '../../core/backend/pronunciation_coach.dart';
import '../../core/backend/pronunciation_report.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../../navigation/nav.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import 'learn_content.dart';
import 'learn_providers.dart';
import 'learn_widgets.dart';
import 'record_take.dart';

/// The route of a mission's pronunciation report (of its last focused redo, with [redo]).
String reportRoute(String missionKey, {bool redo = false}) => redo ? '/report/$missionKey?redo=1' : '/report/$missionKey';

/// The route of a focused redo: the mission's Practise saying, with only [phraseIds] (those its report picked out).
String reworkRoute(String missionKey, List<String> phraseIds) => Uri(path: '/speak/$missionKey', queryParameters: {'focus': phraseIds.join(',')}).toString();

/// When a report waits for LangQuest's AI to be back ([ReportStatus.resting]): until when, while that is still ahead.
/// Null otherwise, and once the AI is back: the report can then be asked for again.
DateTime? _restingUntil(ReportStatus? status, DateTime? restsUntil) =>
    status == ReportStatus.resting && restsUntil != null && DateTime.now().isBefore(restsUntil) ? restsUntil : null;

/// The phrases of a focused redo, from its route's `focus` parameter.
List<String> focusOf(Uri uri) => [
  for (final id in (uri.queryParameters['focus'] ?? '').split(','))
    if (id.isNotEmpty) id,
];

/// At the end of a mission: its pronunciation report being made (one model call for the whole mission), then what it
/// says in short (the estimate, what went well, the first thing to work on) and the way to the whole report. Shown
/// where the mission asked for a report; nothing otherwise.
class MissionReportCard extends ConsumerWidget {
  const MissionReportCard({super.key, required this.chapterKey, required this.missionKey});

  final String chapterKey;
  final String missionKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    final accent = ref.watch(appStateProvider.select((s) => s.accentFor(dark: Theme.of(context).brightness == Brightness.dark)));
    final l10n = context.l10n;
    final status = ref.watch(reportRequestsProvider.select((s) => s[missionKey]));
    final report = ref.watch(missionReportsProvider.select((s) => s[missionKey]));
    final takes = ref.watch(missionTakesProvider.select((s) => s[missionKey]?.length ?? 0));
    final restingUntil = _restingUntil(status, ref.watch(aiRestProvider));
    final Widget content;
    if (status == ReportStatus.listening) {
      content = _Listening(count: takes);
    } else if (restingUntil != null) {
      content = _Resting(until: restingUntil);
    } else if (status == ReportStatus.failed || status == ReportStatus.resting) {
      content = _Failed(
        onRetry: () => ref.read(reportRequestsProvider.notifier).request(chapterKey: chapterKey, missionKey: missionKey),
      );
    } else if (report == null) {
      return const SizedBox.shrink();
    } else {
      final look = pronunciationBandLook(colors, l10n, report.band);
      content = Column(
        key: const ValueKey('report-ready'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ScoreRing(score: report.score, band: report.band, size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.reportCardTitle,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colors.textMuted),
                    ),
                    Text(
                      look.label,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: colors.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (report.summary.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(report.summary, style: TextStyle(fontSize: 14, height: 1.4, color: colors.textSecondary)),
          ],
          if (report.strengths.isNotEmpty) _Point(icon: LucideIcons.check, tone: colors.success, text: report.strengths.first),
          if (report.focus.isNotEmpty) _Point(icon: LucideIcons.target, tone: colors.amberText, text: report.focus.first.title),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.tonalIcon(
              onPressed: () => context.push(reportRoute(missionKey)),
              icon: const Icon(LucideIcons.fileAudio, size: 18),
              label: Text(l10n.reportSee),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 46), backgroundColor: accent.primarySoft, foregroundColor: accent.primaryText),
            ),
          ),
        ],
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.border),
          boxShadow: [BoxShadow(color: colors.shadow, blurRadius: 12, offset: const Offset(0, 3))],
        ),
        child: AnimatedSwitcher(duration: const Duration(milliseconds: 260), child: content),
      ),
    ).withMotion(context, (a) => a.fadeIn(delay: 300.ms, duration: 260.ms).slideY(begin: 0.12, delay: 300.ms, duration: 280.ms));
  }
}

/// A mission's pronunciation report (or its last focused redo's), whole: the estimate for the mission, what went well,
/// what to work on, then each phrase (its words, the tip, the reference voice), and the way to rework the phrases it
/// picked out. While it is being made it says so; when it could not be made, it offers to ask again
/// (while LangQuest's AI rests on the account, it says until when instead).
class PronunciationReportScreen extends ConsumerWidget {
  const PronunciationReportScreen({super.key, required this.missionKey, this.redo = false});

  final String missionKey;
  final bool redo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(learnPlanProvider(missionKey));
    if (plan == null) return const MissionUnavailable();
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    final key = reportKeyOf(missionKey, redo: redo);
    final status = ref.watch(reportRequestsProvider.select((s) => s[key]));
    final reports = ref.watch(missionReportsProvider);
    final report = reports[key];
    final takes = ref.watch(missionTakesProvider.select((s) => s[key]?.length ?? 0));
    final restingUntil = _restingUntil(status, ref.watch(aiRestProvider));
    final rework = [
      for (final id in report?.phrasesToRework ?? const <String>[])
        if (plan.expressionOf(id) != null) id,
    ];

    final Widget body = switch ((status, report)) {
      (ReportStatus.listening, _) => Center(child: _Listening(count: takes, large: true)),
      (ReportStatus.resting, _) when restingUntil != null => Center(child: _Resting(until: restingUntil)),
      (ReportStatus.failed || ReportStatus.resting, _) => Center(
        child: _Failed(
          onRetry: () => ref.read(reportRequestsProvider.notifier).request(chapterKey: plan.mission.chapterKey, missionKey: missionKey, redo: redo),
        ),
      ),
      (_, null) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.reportNone,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.4, color: colors.textSecondary),
          ),
        ),
      ),
      (_, final PronunciationReport report) => _ReportBody(plan: plan, report: report, firstTry: redo ? reports[missionKey] : null, rework: rework),
    };

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(LucideIcons.x, color: colors.textMuted, size: 24),
                    tooltip: l10n.close,
                    onPressed: () => context.popOrHome(),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          redo ? l10n.reportRedoTitle : l10n.reportTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: colors.textPrimary),
                        ),
                        Text(
                          plan.mission.titleIn(plan.source) ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: colors.textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: body),
            if (report != null && status == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: rework.isEmpty
                    ? LearnPrimaryButton(label: l10n.missionBackToPath, icon: LucideIcons.check, onPressed: () => context.popOrHome())
                    : LearnPrimaryButton(
                        label: l10n.reportPractise(rework.length),
                        icon: LucideIcons.repeat,
                        onPressed: () => context.pushReplacement(reworkRoute(missionKey, rework)),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.plan, required this.report, required this.firstTry, required this.rework});

  final MissionLearnPlan plan;
  final PronunciationReport report;

  /// The mission's report, when this one is its redo's: how each phrase sounded the first time.
  final PronunciationReport? firstTry;
  final List<String> rework;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    final look = pronunciationBandLook(colors, l10n, report.band);
    final firstOpen = report.lines.indexWhere((l) => l.toRework);
    // A report holds a dozen phrases at most: built whole.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ScoreRing(score: report.score, band: report.band, size: 84),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(look.label, style: displayStyle(size: 22, color: colors.textPrimary)),
                    if (firstTry != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        l10n.reportFirstTry(pronunciationBandLook(colors, l10n, firstTry!.band).label),
                        style: TextStyle(fontSize: 13, color: colors.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              MeloWidget(state: rework.isEmpty ? MeloState.celebrate : MeloState.happy, size: 64),
            ],
          ),
          if (report.summary.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(report.summary, style: TextStyle(fontSize: 15.5, height: 1.45, color: colors.textPrimary)),
          ],
          if (report.strengths.isNotEmpty) ...[
            _SectionTitle(icon: LucideIcons.thumbsUp, tone: colors.success, text: l10n.reportWentWell),
            for (final s in report.strengths) _Point(icon: LucideIcons.check, tone: colors.success, text: s),
          ],
          if (report.focus.isNotEmpty) ...[
            _SectionTitle(icon: LucideIcons.target, tone: colors.amberText, text: l10n.reportToWork),
            for (final f in report.focus) _FocusItem(plan: plan, focus: f),
          ],
          _SectionTitle(icon: LucideIcons.listChecks, tone: colors.textSecondary, text: l10n.reportPhrases),
          for (final (i, line) in report.lines.indexed)
            _PhraseTile(
              key: ValueKey('report-line-${line.phraseId}'),
              plan: plan,
              line: line,
              firstTry: firstTry?.lineOf(line.phraseId),
              initiallyOpen: i == firstOpen,
            ),
          if (rework.isEmpty) _Point(icon: LucideIcons.partyPopper, tone: colors.success, text: l10n.reportAllClear),
          const SizedBox(height: 14),
          Text(l10n.reportNote, style: TextStyle(fontSize: 12, height: 1.4, color: colors.textMuted)),
        ],
      ),
    );
  }
}

/// The estimate as a ring, in the colour of its band (a dash when nothing was heard).
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, required this.band, this.size = 54});

  final int? score;
  final PronunciationBand band;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    final look = pronunciationBandLook(colors, l10n, band);
    final value = score;
    return Semantics(
      container: true,
      label: value == null ? look.label : '${l10n.pronunciationScore(value)}, ${look.label}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: (value ?? 0) / 100),
                duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => CircularProgressIndicator(
                  value: v,
                  strokeWidth: math.max(4, size / 14),
                  color: look.tone,
                  backgroundColor: look.tone.withValues(alpha: 0.18),
                ),
              ),
            ),
            Text(
              value == null ? '–' : '$value',
              style: TextStyle(fontSize: size * 0.3, fontWeight: FontWeight.w800, color: colors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.tone, required this.text});

  final IconData icon;
  final Color tone;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Icon(icon, size: 18, color: tone),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: colors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.tone, required this.text});

  final IconData icon;
  final Color tone;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: tone),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 14, height: 1.4, color: colors.textSecondary)),
          ),
        ],
      ),
    );
  }
}

/// Something to work on: what it is, how to work on it, and the phrases it was heard in.
class _FocusItem extends StatelessWidget {
  const _FocusItem({required this.plan, required this.focus});

  final MissionLearnPlan plan;
  final ReportFocus focus;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final phrases = [for (final id in focus.phraseIds) ?plan.expressionOf(id)];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.warning.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            focus.title,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: colors.textPrimary),
          ),
          if (focus.tip.isNotEmpty) ...[const SizedBox(height: 4), Text(focus.tip, style: TextStyle(fontSize: 13.5, height: 1.4, color: colors.textSecondary))],
          if (phrases.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in phrases)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      p.text,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: colors.textPrimary),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One phrase of the report: the phrase and its band; opened, the reference voice and how each word sounded.
class _PhraseTile extends StatefulWidget {
  const _PhraseTile({super.key, required this.plan, required this.line, this.firstTry, this.initiallyOpen = false});

  final MissionLearnPlan plan;
  final ReportLine line;
  final ReportLine? firstTry;
  final bool initiallyOpen;

  @override
  State<_PhraseTile> createState() => _PhraseTileState();
}

class _PhraseTileState extends State<_PhraseTile> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    final plan = widget.plan;
    final feedback = widget.line.feedback;
    final expression = plan.expressionOf(widget.line.phraseId);
    final look = pronunciationBandLook(colors, l10n, feedback.band);
    final phrase = expression?.text ?? feedback.heard;
    final score = feedback.score;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _open ? look.tone.withValues(alpha: 0.6) : colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _open,
            label: l10n.reportPhraseSemantics(phrase, score == null ? look.label : '${l10n.pronunciationScore(score)}, ${look.label}'),
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (expression != null)
                            TargetText(expression: expression, track: plan.track, fontSize: 18)
                          else
                            Text(
                              phrase,
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: colors.textPrimary),
                            ),
                          if (expression != null)
                            Text(
                              plan.shortMeaningOf(expression),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: colors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: look.soft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: look.tone.withValues(alpha: 0.6)),
                      ),
                      child: Text(
                        score == null ? look.label : '$score',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: colors.textPrimary),
                      ),
                    ),
                    Icon(_open ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 20, color: colors.textMuted),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: !_open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (expression != null) ListenButtons(text: expression.text, expressionId: expression.id, locale: plan.voiceLocale, compact: true),
                        const SizedBox(height: 8),
                        PronunciationPanel(feedback: feedback, showNote: false),
                        if (widget.firstTry case final first?) ...[
                          const SizedBox(height: 6),
                          Text(
                            l10n.reportFirstTry(
                              first.feedback.score == null
                                  ? pronunciationBandLook(colors, l10n, first.feedback.band).label
                                  : '${l10n.pronunciationScore(first.feedback.score!)}, ${pronunciationBandLook(colors, l10n, first.feedback.band).label}',
                            ),
                            style: TextStyle(fontSize: 12.5, color: colors.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The report being made: the AI listens to every take at once.
class _Listening extends StatelessWidget {
  const _Listening({required this.count, this.large = false});

  final int count;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    return Padding(
      key: const ValueKey('report-listening'),
      padding: EdgeInsets.all(large ? 24 : 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (large) ...[const MeloWidget(state: MeloState.thinking, size: 96), const SizedBox(height: 16)],
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: colors.info)),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  l10n.reportListening(math.max(1, count)),
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: colors.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.reportListeningNote,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// LangQuest's AI rests on this account until [until]: the report waits for it, and nothing is offered to try again
/// before then. No amount or count is shown.
class _Resting extends StatelessWidget {
  const _Resting({required this.until});

  final DateTime until;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    return Padding(
      key: const ValueKey('report-resting'),
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.moon, size: 22, color: colors.textMuted),
          const SizedBox(height: 6),
          Text(
            context.l10n.aiResting(until.toLocal()),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.4, color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// The report could not be made: its takes are kept, so it can be asked for again.
class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    return Padding(
      key: const ValueKey('report-failed'),
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.cloudOff, size: 22, color: colors.textMuted),
          const SizedBox(height: 6),
          Text(
            l10n.reportFailed,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.4, color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => unawaited(onRetry()),
            icon: const Icon(LucideIcons.rotateCcw, size: 16),
            label: Text(l10n.reportRetry),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
          ),
        ],
      ),
    );
  }
}
