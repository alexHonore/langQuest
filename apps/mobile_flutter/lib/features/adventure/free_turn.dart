import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/learning/journey.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import 'turn_layout.dart';

/// Open production after the supported dialogue. A fixed-answer checker cannot
/// judge a new date, a negotiated price or a personal story. These takes are
/// never submitted to it, never raise mastery and don't create a report.
class FreeTurn extends ConsumerStatefulWidget {
  const FreeTurn({super.key, required this.plan, required this.path, required this.done});
  final MissionLearnPlan plan;
  final Journey path;
  final VoidCallback done;
  @override
  ConsumerState<FreeTurn> createState() => _FreeTurnState();
}

class _FreeTurnState extends ConsumerState<FreeTurn> {
  int _index = 0;
  bool _example = false;
  bool _pending = false;
  bool _accepted = false;

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final l = context.l10n;
    final plan = widget.plan;
    final key = plan.mission.key;
    final level = widget.path.level;
    final spoken = plan.exchanges.where((x) => x.cue != null && !x.answer.intentKey.contains('greet') && !x.answer.intentKey.contains('thank')).toList();
    final candidates = spoken.isEmpty ? plan.exchanges : spoken;
    final count = widget.path.minutes == 15 ? candidates.length.clamp(1, 3) : 1;
    final exchange = candidates[_index];
    final cue = exchange.cue;
    final model = exchange.answer;
    final target = switch (plan.mission.blueprintKey) {
      'greet_and_introduce' => l.journeyFreeMeet,
      'cafe_order_drink' => l.journeyFreeCafe,
      'market_ask_price' => l.journeyFreeMarket,
      'make_weekend_plans' => l.journeyFreeTime,
      'ask_directions' => l.journeyFreeDirections,
      'lost_luggage' => l.journeyFreeLuggage,
      'friendly_debate' => l.journeyFreeDebate,
      'tell_a_story' => l.journeyFreeStory,
      _ => plan.mission.sceneNoteIn(plan.source) ?? plan.promptMeaningOf(model),
    };
    final detail = level == StartingLevel.expert
        ? l.journeyHardGoal
        : level == StartingLevel.conversational
        ? l.journeyMemoryGoal
        : l.journeyNoviceGoal;
    final quiet = app.progress.quietMissions.contains(key);
    return TurnLayout(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(count > 1 ? '${l.journeyFree} · ${_index + 1}/$count' : l.journeyFree, style: displayStyle(size: 21, color: app.accent.primaryText)),
          const SizedBox(height: 12),
          if (_index == 0)
            Text(
              target,
              textAlign: TextAlign.center,
              style: TextStyle(color: app.colors.textPrimary, fontSize: 17, height: 1.35),
            )
          else if (cue != null) ...[
            TargetText(expression: cue, track: plan.track, textAlign: TextAlign.center),
            ListenButtons(text: cue.text, expressionId: cue.id, locale: plan.voiceLocale, compact: true),
          ],
          const SizedBox(height: 10),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: app.colors.textSecondary),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _example = !_example),
            icon: Icon(_example ? LucideIcons.eyeOff : LucideIcons.lightbulb, size: 17),
            label: Text(_example ? l.journeyTrial : l.journeyReveal),
          ),
          if (_example) ...[
            TargetText(expression: model, track: plan.track, textAlign: TextAlign.center, fontSize: 19),
            Text(plan.shortMeaningOf(model), textAlign: TextAlign.center),
            ListenButtons(text: model.text, expressionId: model.id, locale: plan.voiceLocale, compact: true),
          ],
        ],
      ),
      actions: [
        if (!quiet) ...[
          if (!_pending && !_accepted && ref.watch(takeRecorderFactoryProvider) != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                l.journeyActual,
                textAlign: TextAlign.center,
                style: TextStyle(color: app.colors.textSecondary, fontSize: 13),
              ),
            ),
          RecordTake(
            key: ValueKey(_index),
            centered: true,
            onRecordStart: () => setState(() => _accepted = false),
            onPending: (pending) => setState(() => _pending = pending),
            onTake: (_) => setState(() => _accepted = true),
          ),
        ],
        if (!_pending)
          TextButton(
            onPressed: () {
              if (_accepted) {
                final path = ref.read(appStateProvider).learner.journey;
                if (path != null) ref.read(appStateProvider.notifier).setJourney(path.visit('$key/free/$_index'));
              }
              if (_index + 1 < count && (_accepted || quiet)) {
                setState(() {
                  _example = false;
                  _accepted = false;
                  _index++;
                });
              } else {
                widget.done();
              }
            },
            child: Text(_accepted || quiet ? l.next : l.journeySkip),
          ),
      ],
    );
  }
}
