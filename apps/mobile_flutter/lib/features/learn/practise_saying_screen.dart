import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/backend/pronunciation_report.dart';
import '../../core/backend/speech_check.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../l10n/l10n.dart';
import '../../navigation/nav.dart';
import '../adventure/meaning_check.dart';
import 'learn_providers.dart';
import 'learn_widgets.dart';
import 'pronunciation_report_screen.dart';
import 'real_examples_sheet.dart';
import 'record_take.dart';

/// Practise saying a mission's phrases, one at a time: hear the reference, record yourself, play both back. The
/// listen / record / compare coach of ADR-006 — no pronunciation score (no acoustic assessor here), nothing credited on
/// this device; a signed-in learner whose course the server can check is told whether each take was understood.
/// Opened from the mission path once its Learn stop is done, only where the device can record.
///
/// With [focus], it is a focused redo: only the phrases a pronunciation report picked out, whose takes are kept for the
/// redo's own report, asked for at the end ("See how it went").
class PractiseSayingScreen extends ConsumerStatefulWidget {
  final String missionKey;

  /// The phrases of a focused redo (bundle ids); empty for all the mission's phrases.
  final List<String> focus;

  const PractiseSayingScreen({super.key, required this.missionKey, this.focus = const []});

  @override
  ConsumerState<PractiseSayingScreen> createState() => _PractiseSayingScreenState();
}

class _PractiseSayingScreenState extends ConsumerState<PractiseSayingScreen> {
  int _index = 0;
  late final SpeechService _speech;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
  }

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  void _go(int index) {
    _speech.stop();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(learnPlanProvider(widget.missionKey));
    if (plan == null) return const MissionUnavailable();
    final redo = widget.focus.isNotEmpty;
    final phrases = redo ? {for (final id in widget.focus) ?plan.expressionOf(id)}.toList() : plan.phrases;
    if (phrases.isEmpty) return const MissionUnavailable();
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    final l10n = context.l10n;
    final index = _index.clamp(0, phrases.length - 1);
    final phrase = phrases[index];
    final last = index == phrases.length - 1;
    final note = plan.noteOf(phrase);
    final redoKey = reportKeyOf(widget.missionKey, redo: true);
    // A redo ends on its report once something was said; otherwise it just closes.
    final redoSaid = redo && ref.watch(missionTakesProvider.select((s) => s[redoKey]?.isNotEmpty ?? false));
    void advance() {
      if (!last) {
        _go(index + 1);
      } else if (redoSaid) {
        unawaited(ref.read(reportRequestsProvider.notifier).request(chapterKey: plan.mission.chapterKey, missionKey: widget.missionKey, redo: true));
        context.pushReplacement(reportRoute(widget.missionKey, redo: true));
      } else {
        context.popOrHome();
      }
    }

    final check = redo ? null : prepareExpression(context, ref, plan, phrase);
    final missionTitle = plan.mission.titleIn(plan.source) ?? '';

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            LearnTopBar(
              title: redo ? l10n.reportRedoSayingTitle(missionTitle) : l10n.practiseSayingTitle(missionTitle),
              step: index + 1,
              total: phrases.length,
              onClose: () => context.popOrHome(),
            ),
            if (check != null)
              Expanded(
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: check),
              )
            else ...[
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (redo)
                        Text(
                          l10n.reportRedoIntro,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13.5, height: 1.4, color: colors.textSecondary),
                        ),
                      Padding(
                        key: ValueKey('phrase-$index'),
                        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
                        child: Column(
                          children: [
                            TargetText(expression: phrase, track: plan.track, fontSize: 26, textAlign: TextAlign.center),
                            const SizedBox(height: 8),
                            Text(
                              plan.meaningOf(phrase),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 16, color: colors.textSecondary),
                            ),
                            if (note != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                note,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, height: 1.35, color: colors.textMuted),
                              ),
                            ],
                            const SizedBox(height: 16),
                            ListenButtons(text: phrase.text, expressionId: phrase.id, locale: plan.voiceLocale),
                            RealExamplesButton(expression: phrase, track: plan.track, source: plan.source),
                            const SizedBox(height: 12),
                            // A fresh recorder per phrase: the previous take is dropped with it.
                            RecordTake(
                              key: ValueKey('say-$index'),
                              voiceLocale: plan.voiceLocale,
                              centered: true,
                              onAttemptLimit: advance,
                              check: SpeechTarget(expressionId: phrase.id, chapterKey: plan.mission.chapterKey, missionKey: plan.mission.key),
                              report: redo ? TakeReport.redo : TakeReport.mission,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        ref.watch(speechCheckerProvider) == null ? l10n.practiseSayingNote : l10n.practiseSayingNoteChecked,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, height: 1.4, color: colors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    if (index > 0) ...[
                      IconButton.outlined(icon: const Icon(LucideIcons.chevronLeft), tooltip: l10n.previousPhrase, onPressed: () => _go(index - 1)),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: LearnPrimaryButton(
                        label: !last
                            ? l10n.cardsNextPhrase
                            : redoSaid
                            ? l10n.reportSeeResult
                            : l10n.practiseSayingDone,
                        icon: last ? LucideIcons.check : LucideIcons.chevronRight,
                        onPressed: advance,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
