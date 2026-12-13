import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backend/pronunciation_report.dart';
import '../../core/backend/speech_check.dart';
import '../../core/content/content_models.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import 'story_widgets.dart';

/// A rehearsal can check recognition, but it isn't an independent reply,
/// and its recording doesn't belong in the end-of-mission report.
class PracticeSpeech extends ConsumerStatefulWidget {
  const PracticeSpeech({super.key, required this.plan, required this.line, required this.done, this.onLimit});
  final MissionLearnPlan plan;
  final Expression line;
  final VoidCallback done;
  final VoidCallback? onLimit;

  @override
  ConsumerState<PracticeSpeech> createState() => _PracticeSpeechState();
}

class _PracticeSpeechState extends ConsumerState<PracticeSpeech> {
  bool _pending = false;
  TakeOutcome? _outcome;
  Timer? _next;

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final word = widget.line;
    final l = context.l10n;
    final quiet = ref.watch(appStateProvider.select((s) => s.progress.quietMissions.contains(plan.mission.key)));
    final record = speakingRequired(ref) && !quiet;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (record)
          RecordTake(
            key: ValueKey(word.id),
            centered: true,
            report: TakeReport.none,
            voiceLocale: plan.voiceLocale,
            check: SpeechTarget(expressionId: word.id, excerpt: word.text, reading: word.romanization),
            onRecordStart: () {
              ref.read(speechServiceProvider).stop();
              _next?.cancel();
              if (_outcome != null) setState(() => _outcome = null);
            },
            onAttemptLimit: widget.onLimit ?? widget.done,
            onPending: (value) => setState(() => _pending = value),
            onTake: (outcome) {
              setState(() => _outcome = outcome);
              if (outcome == TakeOutcome.understood) _next = Timer(const Duration(milliseconds: 750), widget.done);
            },
          ),
        if (!_pending && _outcome != TakeOutcome.understood)
          if (!record || _outcome == TakeOutcome.recorded || _outcome == TakeOutcome.unchecked)
            LearnPrimaryButton(key: const ValueKey('practice-no-mic'), color: storyPurple, label: !record ? l.firstNoMic : l.next, onPressed: widget.done)
          else
            TextButton(
              key: const ValueKey('practice-no-mic'),
              onPressed: widget.done,
              style: TextButton.styleFrom(foregroundColor: accentOf(context)),
              child: Text(_outcome == null ? l.firstNoMic : l.speechSkip),
            ),
      ],
    );
  }
}
