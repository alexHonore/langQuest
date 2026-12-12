import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/backend/server_voice.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../../navigation/nav.dart';
import '../learn/learn_content.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import 'story_stage.dart';
import '../characters/clay_face.dart';
import 'drink.dart';
import 'encounter.dart';
import 'turn_layout.dart';

class EncounterScreen extends ConsumerStatefulWidget {
  final String missionKey;
  const EncounterScreen({super.key, required this.missionKey});
  @override
  ConsumerState<EncounterScreen> createState() => _EncounterScreenState();
}

class _EncounterScreenState extends ConsumerState<EncounterScreen> {
  late final SpeechService _speech;
  Expression? _choice;
  bool _repeat = false;
  bool _pending = false;
  bool _finished = false;
  final _checks = LessonSpeech();
  bool _deferred = false;
  bool _failed = false;
  bool _speaking = false;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final plan = ref.read(learnPlanProvider(widget.missionKey));
      if (plan != null) _say(plan, Encounter.of(plan)?.cue);
    });
  }

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  Future<void> _say(MissionLearnPlan plan, Expression? phrase, {bool slow = false}) async {
    final token = ++_token;
    _speech.stop();
    setState(() => _speaking = false);
    if (phrase == null || phrase.id.startsWith('visit/')) return;
    final voice = await ref.read(lineVoiceProvider(plan.voiceLocale).future);
    if (!mounted || token != _token || !voice.canSay(expressionId: phrase.id)) return;
    setState(() => _speaking = true);
    await voice.say(text: phrase.text, expressionId: phrase.id, slow: slow);
    if (mounted && token == _token) setState(() => _speaking = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final plan = ref.watch(learnPlanProvider(widget.missionKey));
    if (plan == null) return const MissionUnavailable();
    final script = Encounter.of(plan);
    if (script == null) return const MissionUnavailable();
    final l = context.l10n;
    final c = app.colors;
    final path = app.learner.journey;
    final choice = _choice;
    final quiet = app.progress.quietMissions.contains(widget.missionKey);
    final alternate = choice?.id == script.alternate.id;

    final size = MediaQuery.sizeOf(context);
    final short = size.height < 700;
    final cue = script.cue;
    final sceneHeight = (size.height * (short ? 0.2 : 0.28)).clamp(92.0, 212.0);
    final setup = switch (script.visit) {
      Visit.cafe => l.journeyOrder,
      Visit.market => l.journeyBuy,
      Visit.weekend => l.journeyInvite,
    };
    final outcome = _deferred
        ? l.reviewReady
        : switch (script.visit) {
            Visit.cafe => l.journeyCup,
            Visit.market => alternate ? l.journeyDeclined : l.journeyPurchased,
            Visit.weekend => alternate ? l.journeyRescheduled : l.journeyDeclined,
          };

    void next() => context.pushReplacement('/mission/${widget.missionKey}');
    void finish({bool deferred = false}) {
      if (choice == null) return;
      if (path != null) {
        final progress = deferred ? path.observe(choice.id, withoutHelp: false) : path;
        final result = progress.visit('${widget.missionKey}/${choice.key}');
        ref.read(appStateProvider.notifier).setJourney(_repeat ? result.visit('${widget.missionKey}/repeat') : result);
      }
      _checks.stage(ref, plan.mission);
      setState(() {
        _deferred = deferred;
        _finished = true;
      });
      _say(plan, !deferred && alternate ? script.followUp : null);
    }

    Widget tile(Expression line) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: () {
            setState(() => _choice = line);
            _say(plan, line);
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: short ? 9 : 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    plan.shortMeaningOf(line),
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: c.textPrimary),
                  ),
                ),
                Icon(LucideIcons.arrowRight, size: 19, color: app.accent.primaryText),
              ],
            ),
          ),
        ),
      ),
    );

    final display = _finished && !_deferred && alternate && script.followUp != null ? script.followUp! : choice ?? cue;
    final hasAudio = !display.id.startsWith('visit/');
    final silentOption = choice != null && !_finished;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            LearnTopBar(
              title: l.journeyChallenge,
              step: _finished
                  ? 3
                  : choice == null
                  ? 1
                  : 2,
              total: 3,
              onClose: () => context.popOrHome(),
            ),
            if (size.height >= 550)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: StoryStage(
                  plan: plan,
                  height: sceneHeight,
                  speaking: _speaking && !display.byLearner,
                  cue: _finished && !_deferred ? const ClayCue(ClayReaction.pleased, 1) : null,
                  prop: _finished && !_deferred
                      ? KeyedSubtree(
                          key: ValueKey(choice?.key),
                          child: _Result(visit: script.visit, alternate: alternate, track: plan.track.id),
                        )
                      : null,
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: TurnLayout(
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _finished
                            ? outcome
                            : choice == null
                            ? setup
                            : l.journeyTakeAway,
                        textAlign: TextAlign.center,
                        style: displayStyle(size: _finished ? 21 : 16, color: app.accent.primaryText),
                      ),
                      SizedBox(height: short ? 6 : 16),
                      TargetText(expression: display, track: plan.track, fontSize: short ? 20 : 25, textAlign: TextAlign.center),
                      const SizedBox(height: 5),
                      Text(
                        plan.shortMeaningOf(display),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, color: c.textSecondary),
                      ),
                      if (hasAudio) ListenButtons(text: display.text, locale: plan.voiceLocale, expressionId: display.id, compact: true),
                      if (_repeat && choice == null) TargetText(expression: script.repeat, track: plan.track, fontSize: 17, textAlign: TextAlign.center),
                      if (choice == null && !short)
                        Text(
                          l.journeyDialogue,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14, color: c.textSecondary),
                        ),
                    ],
                  ),
                  actions: [
                    if (choice == null) ...[
                      TextButton.icon(
                        onPressed: () {
                          setState(() => _repeat = true);
                          _say(plan, cue, slow: true);
                        },
                        icon: const Icon(LucideIcons.turtle, size: 18),
                        label: Text(_repeat ? l.journeyTryAgain : l.journeyAskAgain),
                      ),
                      tile(script.first),
                      tile(script.alternate),
                    ] else ...[
                      if (silentOption && !quiet)
                        RecordTake(
                          centered: true,
                          check: lessonTarget(choice, plan.mission, app.content),
                          lesson: _checks,
                          onAttemptLimit: () => finish(deferred: true),
                          onTake: (outcome) => setState(() => _failed = outcome != TakeOutcome.understood),
                          onPending: (value) => setState(() => _pending = value),
                          onRecordStart: () {
                            _token++;
                            setState(() => _failed = false);
                            _speech.stop();
                          },
                        ),
                      if (!_pending)
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _choice = null;
                              _deferred = false;
                              _failed = false;
                              _finished = false;
                            });
                            _say(plan, cue);
                          },
                          child: Text(l.journeyShift),
                        ),
                      if (!_pending)
                        LearnPrimaryButton(
                          label: _finished
                              ? l.journeyTrial
                              : _failed
                              ? l.speechSkip
                              : l.next,
                          icon: LucideIcons.arrowRight,
                          onPressed: _finished ? next : finish,
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.visit, required this.alternate, required this.track});
  final Visit visit;
  final bool alternate;
  final String track;
  @override
  Widget build(BuildContext context) {
    final large = track == 'russian'
        ? alternate
        : track == 'spanish-latin-american'
        ? !alternate
        : false;
    final iced = track == 'chinese-simplified' && !alternate;
    final sugar = track == 'lingala' && alternate;
    final milk = ['swahili', 'spanish-spain', 'arabic-moroccan'].contains(track) && !alternate;
    final outcome = switch (visit) {
      Visit.cafe => Drink(large: large, iced: iced, sugar: sugar, milk: milk),
      Visit.market => _badge(alternate ? LucideIcons.hand : LucideIcons.shoppingBag),
      Visit.weekend => _badge(alternate ? LucideIcons.calendarCheck : LucideIcons.calendarX),
    };
    return outcome.withMotion(context, (a) => a.fadeIn(duration: 320.ms).slideY(begin: .45, end: 0, curve: Curves.easeOutBack, duration: 540.ms));
  }

  Widget _badge(IconData icon) => CircleAvatar(
    radius: 32,
    backgroundColor: Colors.white,
    child: Icon(icon, size: 36, color: const Color(0xff604ce1)),
  );
}
