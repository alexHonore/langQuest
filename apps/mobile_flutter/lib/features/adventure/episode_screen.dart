import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/ambience.dart';
import '../../core/backend/server_voice.dart';
import '../../core/backend/speech_check.dart';
import '../../core/backend/pronunciation_report.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/learning/journey.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../characters/clay_face.dart';
import '../learn/learn_content.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import '../scenes/scene_ambience.dart';
import 'drink.dart';
import 'encounter.dart';
import 'episode.dart';
import 'episode_cards.dart';
import 'story_stage.dart';
import 'story_widgets.dart';
import 'turn_layout.dart';

enum _Beat { meet, model, respond, recap }

class EpisodeScreen extends ConsumerStatefulWidget {
  const EpisodeScreen({super.key, required this.missionKey, this.byEar = false});
  final String missionKey;
  final bool byEar;
  @override
  ConsumerState<EpisodeScreen> createState() => _EpisodeScreenState();
}

class _EpisodeScreenState extends ConsumerState<EpisodeScreen> {
  late final AmbienceController _ambience;
  late final SpeechService _speech;
  late _Beat _beat;
  final _answers = <StoryReply>[];
  int _index = 0, _sequence = 0, _reaction = 0;
  bool _responding = false, _speaking = false, _sound = true, _hint = false, _translated = false, _helped = false, _pending = false, _verify = false;
  bool _retry = false;
  bool get _byEar => widget.byEar || _retry;
  Expression? _selected;
  ClayCue? _cue;

  @override
  void initState() {
    super.initState();
    _ambience = AmbienceController(ref.read(ambienceLoopFactoryProvider));
    _speech = ref.read(speechServiceProvider);
    _beat = widget.byEar ? _Beat.respond : _Beat.meet;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final plan = ref.read(learnPlanProvider(widget.missionKey));
      if (plan == null) return;
      _room(plan);
      _say(plan, Episode.of(plan)?.turns.first.question);
    });
  }

  void _room(MissionLearnPlan plan) {
    if (!_sound || _beat == _Beat.recap || !ref.read(appStateProvider).learner.placeSounds) {
      _ambience.stop();
    } else if (ambienceOf(sceneIdForMission(plan.mission)) case final place?) {
      _ambience.play(place);
    }
  }

  @override
  void dispose() {
    _sequence++;
    _speech.stop();
    _ambience.stop();
    super.dispose();
  }

  void _stop() {
    _sequence++;
    _speech.stop();
    setState(() => _speaking = false);
  }

  Future<void> _say(MissionLearnPlan plan, Expression? line, {bool slow = false, bool replay = false}) async {
    _stop();
    if (line == null || line.id.startsWith('visit/')) return;
    if (!_sound) {
      if (!replay) return;
      setState(() => _sound = true);
      _room(plan);
    }
    final token = _sequence;
    final voice = await ref.read(lineVoiceProvider(plan.voiceLocale).future);
    if (!mounted || token != _sequence || !voice.canSay(expressionId: line.id)) return;
    setState(() => _speaking = !line.byLearner);
    try {
      await voice.say(text: line.text, expressionId: line.id, slow: slow);
    } finally {
      if (mounted && token == _sequence) setState(() => _speaking = false);
    }
  }

  void _resetTurn() {
    _chosenReply = null;
    _hint = false;
    _translated = false;
    _helped = false;
    _responding = false;
    _pending = false;
    _verify = false;
  }

  void _practice(MissionLearnPlan plan, Episode episode, {bool retry = false}) {
    setState(() {
      _beat = _Beat.respond;
      _index = 0;
      if (retry) _selected = _answers.firstOrNull?.line ?? _selected;
      _answers.clear();
      _retry = retry;
      _cue = null;
      _resetTurn();
    });
    _room(plan);
    _say(plan, episode.turns.first.question);
  }

  Future<void> _answer(MissionLearnPlan plan, Episode episode, Expression line, ReplyMode mode) async {
    if (_responding || _beat != _Beat.respond) return;
    _stop();
    final last = _index == episode.turns.length - 1;
    setState(() {
      _responding = true;
      _answers.add((line: line, mode: mode));
      _cue = ClayCue(ClayReaction.pleased, ++_reaction);
    });
    final store = ref.read(appStateProvider.notifier);
    final journey = ref.read(appStateProvider).learner.journey;
    if (journey != null) {
      // Matching the model on a keyboard or picking a card is practice.
      // Only server-verified independent speech can fade future support.
      final updated = switch (mode) {
        ReplyMode.independent || ReplyMode.helped => journey.observe(line.id, withoutHelp: mode == ReplyMode.independent),
        ReplyMode.local => journey.selfCheck(line.id, matched: true),
        _ => journey,
      };
      store.setJourney(last ? updated.visit('episode/${plan.mission.key}') : updated);
    }
    if (!context.reduceMotion) await Future<void>.delayed(Duration(milliseconds: last ? 1650 : 760));
    if (!mounted) return;
    setState(() {
      _resetTurn();
      if (last) {
        _beat = _Beat.recap;
      } else {
        _index++;
        _cue = ClayCue(ClayReaction.surprise, ++_reaction);
      }
    });
    if (last) {
      _ambience.stop();
    } else {
      _say(plan, episode.turns[_index].question);
    }
  }

  Future<void> _type(BuildContext context, MissionLearnPlan plan, Episode episode) async {
    final answer = await showModalBottomSheet<Expression>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _WriteReply(turn: episode.turns[_index]),
    );
    if (mounted && answer != null) _answer(plan, episode, answer, ReplyMode.typed);
  }

  Future<void> _showReplies(BuildContext context, MissionLearnPlan plan, Episode episode) async {
    _helped = true;
    final turn = episode.turns[_index];
    final l = context.l10n;
    final result = await showModalBottomSheet<({Expression line, bool practice})>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.storyReply, style: displayStyle(size: 22, color: inkOf(context))),
              for (final line in turn.replies) ...[
                const SizedBox(height: 16),
                StoryCard(
                  padding: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TargetText(expression: line, track: plan.track, fontSize: 20),
                      const SizedBox(height: 5),
                      Text(plan.shortMeaningOf(line)),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            icon: const Icon(LucideIcons.mic, size: 17),
                            label: Text(l.storyHoldTip),
                            onPressed: () => Navigator.pop(context, (line: line, practice: true)),
                          ),
                          TextButton.icon(
                            icon: const Icon(LucideIcons.arrowRight, size: 17),
                            label: Text(l.journeyMode),
                            onPressed: () => Navigator.pop(context, (line: line, practice: false)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result.practice) {
      setState(() {
        if (_index == 0) _selected = result.line;
        _chosenReply = result.line;
        _hint = true;
        _verify = false;
      });
      _say(plan, result.line);
    } else {
      _answer(plan, episode, result.line, ReplyMode.model);
    }
  }

  Expression? _chosenReply;

  Widget? _prop(MissionLearnPlan plan, Episode episode) {
    final finished = _answers.length == episode.turns.length;
    final other = finished && _answers.last.line.id == episode.turns.last.other?.id;
    if (episode.visit == Visit.market && finished) {
      return other
          ? const SizedBox.shrink(key: ValueKey('decline'))
          : const CircleAvatar(
              key: ValueKey('bag'),
              backgroundColor: Color(0xffffedd5),
              child: Icon(LucideIcons.shoppingBag, color: Color(0xffad5a2a)),
            );
    }
    if (episode.visit != Visit.cafe) return null;
    final track = plan.track.id;
    final swapped = (_answers.firstOrNull?.line ?? _selected)?.key == 'request_drink_variant_7';
    final juice = swapped && track == 'spanish-latin-american';
    final large = finished && (track == 'russian' && other || track == 'spanish-latin-american' && !other);
    final milk = track == 'russian' && !swapped || track == 'chinese-simplified' && !swapped || const ['swahili', 'arabic-moroccan', 'spanish-spain'].contains(track) && !other;
    return Transform.scale(
      key: ValueKey((swapped, finished, other)),
      alignment: Alignment.bottomCenter,
      scale: large
          ? 1.26
          : finished
          ? 1
          : .88,
      child: Drink(large: large, iced: track == 'chinese-simplified' && finished && !other, milk: milk, sugar: track == 'lingala' && other, juice: juice),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final plan = ref.watch(learnPlanProvider(widget.missionKey));
    if (plan == null) return const MissionUnavailable();
    final episode = Episode.of(plan);
    if (episode == null) return const MissionUnavailable();
    final voice = ref.watch(lineVoiceProvider(plan.voiceLocale)).asData?.value;
    final l = context.l10n;
    final turn = episode.turns[_index];
    final question = turn.question;
    final model = _index == 0 ? (_selected ?? turn.model) : turn.model;
    final target = turn.replies.where((line) => line.id == _chosenReply?.id).firstOrNull ?? model;
    bool recorded(Expression line) => !line.id.startsWith('visit/') && (voice?.canSay(expressionId: line.id) ?? false);
    final dark = _beat == _Beat.respond;
    final place = sceneTitle(l, sceneIdForMission(plan.mission));
    final name = plan.characterName.isEmpty ? place : partnerName(plan);
    final task = storyTitle(l, plan.mission, plan.source);
    final title = switch (_beat) {
      _Beat.meet => episode.visit == Visit.cafe ? l.storyAt(name) : task,
      _Beat.model => task,
      _Beat.respond => name == place ? place : '$name · $place',
      _Beat.recap => l.journeySummary,
    };
    final example = turn.other != null && _answers.lastOrNull?.line.id != turn.other?.id ? turn.other! : turn.model;
    final spoken = switch (_beat) {
      _Beat.model => model,
      _Beat.recap => example,
      _ => question,
    };
    void home() => context.go('/');
    void sound() {
      setState(() => _sound = !_sound);
      _room(plan);
      _say(plan, spoken);
    }

    final h = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical;
    final small = h < 720;
    final inset = small ? 14.0 : 20.0;
    Widget body(BuildContext context) {
      final current = switch (_beat) {
        _Beat.meet => TurnLayout(
          top: true,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: small ? 6 : 12),
              StoryStage(plan: plan, height: (h * (h < 635 ? .235 : .30)).clamp(98.0, 265.0), speaking: _speaking, prop: _prop(plan, episode)),
              SizedBox(height: small ? 10 : 16),
              if (question != null)
                StoryDialogue(
                  plan: plan,
                  line: question,
                  name: name,
                  ai: voice?.aiFor(question.id) ?? false,
                  say: recorded(question) ? (slow) => _say(plan, question, slow: slow, replay: true) : null,
                )
              else
                StoryTip(l.storyLead),
              SizedBox(height: small ? 12 : 20),
              Row(
                children: [
                  StoryBadge(storyIcon(plan.mission), warm: true),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (h >= 635)
                          Text(
                            task,
                            style: TextStyle(fontSize: 16, color: inkOf(context), fontWeight: FontWeight.w700),
                          ),
                        const SizedBox(height: 3),
                        Text(storyGoal(l, plan), style: TextStyle(fontSize: 14, color: mutedOf(context), height: 1.35)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            LearnPrimaryButton(
              label: recorded(model) ? l.storyOpen : l.storyModel,
              color: storyPurple,
              icon: LucideIcons.play,
              onPressed: () {
                setState(() => _beat = _Beat.model);
                _say(plan, model);
              },
            ),
          ],
        ),
        _Beat.model => EpisodeModel(
          plan: plan,
          turn: turn,
          choice: model,
          script: app.scriptDisplay,
          select: (line) {
            setState(() => _selected = line);
            _say(plan, line);
          },
          say: recorded(model) ? (slow) => _say(plan, model, slow: slow, replay: true) : null,
          start: () => _practice(plan, episode),
        ),
        _Beat.respond => _conversation(context, plan, episode, voice, target, h, app),
        _Beat.recap => EpisodeRecap(
          plan: plan,
          episode: episode,
          replies: _answers,
          example: example,
          say: recorded(example) ? () => _say(plan, example, replay: true) : null,
          retry: () => _practice(plan, episode, retry: true),
          home: home,
        ),
      };
      return Scaffold(
        backgroundColor: paperOf(context),
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: dark ? storyNight : null),
          child: SafeArea(
            child: Column(
              children: [
                StoryHeader(title: title, step: dark ? null : _beat.index + 1, exit: home, sound: _sound, toggle: sound),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: KeyedSubtree(
                      key: ValueKey(_beat),
                      child: current,
                    ).withMotion(context, (a) => a.fadeIn(duration: 260.ms).slideY(begin: .035, end: 0, curve: Curves.easeOut, duration: 380.ms)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return dark
        ? Theme(
            data: buildAppTheme(app.callColors, app.callAccent, isDark: true),
            child: Builder(builder: body),
          )
        : body(context);
  }

  Widget _conversation(BuildContext context, MissionLearnPlan plan, Episode episode, LineVoice? voice, Expression target, double height, AppState app) {
    final turn = episode.turns[_index];
    final l = context.l10n;
    final line = turn.question;
    final previous = _answers.lastOrNull?.line;
    final small = height < 720;
    final gap = SizedBox(height: small ? 8.0 : 16.0);
    final compact = height < 660 && (_hint || _verify || _translated);
    final stage =
        (height *
                (compact
                    ? .155
                    : small
                    ? .215
                    : .255))
            .clamp(76.0, 235.0);
    final recorded = !target.id.startsWith('visit/');
    final hint = plan.shortMeaningOf(target);
    final double font = compact
        ? 18
        : small || (line?.text.length ?? 0) > 48
        ? 22
        : 27;
    final canRecord = ref.watch(takeRecorderFactoryProvider) != null && !app.progress.quietMissions.contains(plan.mission.key);
    final fallback = previous == null ? l.storyLead : l.storyHoldTip;
    void heard(TakeOutcome outcome) {
      switch (outcome) {
        case TakeOutcome.understood:
          _answer(plan, episode, target, _helped ? ReplyMode.helped : ReplyMode.independent);
        case TakeOutcome.notUnderstood:
          setState(() {
            _cue = ClayCue(ClayReaction.puzzled, ++_reaction);
            _helped = true;
            _hint = true;
          });
        case TakeOutcome.recorded || TakeOutcome.unchecked:
          setState(() => _verify = true);
      }
    }

    void help() {
      setState(() {
        _hint = !_hint;
        if (_hint) _translated = false;
        _helped = true;
      });
      if (_hint) _say(plan, target);
    }

    return TurnLayout(
      top: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          StoryStage(plan: plan, height: stage, speaking: _speaking, cue: _cue, greet: false, night: true, prop: _prop(plan, episode)),
          gap,
          if (previous != null && !compact && !(small && (_hint || _verify || _translated))) ...[
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                key: ValueKey(previous.id),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(
                  color: Color(0xff4a4166),
                  borderRadius: BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomLeft: Radius.circular(18), bottomRight: Radius.circular(4)),
                ),
                child: Text(writtenAs(app.scriptDisplay, previous.text, previous.romanization).lead, style: const TextStyle(fontSize: 15, color: Colors.white)),
              ).withMotion(context, (a) => a.fadeIn(duration: 200.ms).slideX(begin: .12, end: 0, duration: 280.ms)),
            ),
            gap,
          ],
          if (!_responding)
            Column(
              key: ValueKey(_index),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StorySpeaker(partnerName(plan).toUpperCase(), ai: line != null && (voice?.aiFor(line.id) ?? false)),
                SizedBox(height: small ? 6 : 11),
                if (line != null)
                  TargetText(expression: line, track: plan.track, fontSize: font, color: Colors.white)
                else
                  Text(
                    fallback,
                    style: displayStyle(size: font, color: Colors.white),
                  ),
                if (line == null || (_translated && !_verify)) ...[
                  const SizedBox(height: 5),
                  Text(line == null ? hint : plan.shortMeaningOf(line), style: TextStyle(color: mutedOf(context), fontSize: 16)),
                ],
                gap,
                if (!_verify)
                  FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        if (line != null && (voice?.canSay(expressionId: line.id) ?? false)) ...[
                          StoryChip(LucideIcons.rotateCcw, l.storyAgain, () => _say(plan, line, replay: true)),
                          const SizedBox(width: 8),
                        ],
                        if (line != null) ...[
                          StoryChip(
                            LucideIcons.languages,
                            l.storyGuide,
                            () => setState(() {
                              _translated = !_translated;
                              if (_translated) _hint = false;
                              _helped = true;
                            }),
                          ),
                          const SizedBox(width: 8),
                        ],
                        StoryChip(LucideIcons.lightbulb, l.callHint, help),
                      ],
                    ),
                  ),
                if (_hint || _verify) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TargetText(expression: target, track: plan.track, fontSize: 18, color: accentOf(context)),
                      ),
                      if (recorded && (voice?.canSay(expressionId: target.id) ?? false))
                        IconButton(tooltip: l.storyAgain, onPressed: () => _say(plan, target, replay: true), icon: const Icon(LucideIcons.volume2, size: 19)),
                    ],
                  ),
                  Text(hint, style: TextStyle(fontSize: 14, color: mutedOf(context))),
                ] else if (_index > 0 && turn.other != null && !_pending && !_byEar && !_translated && height >= 690)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final option in turn.replies)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: Semantics(
                                selected: target == option,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    backgroundColor: target == option ? storyPurple : null,
                                    side: BorderSide(color: target == option ? storyPurple : Colors.white30),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                  ),
                                  onPressed: () => setState(() => _chosenReply = option),
                                  child: Text(plan.shortMeaningOf(option), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, height: 1.3)),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                else if (_index == 0 && !_byEar && app.learner.journey?.level == StartingLevel.beginner && line != null && !_translated)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(hint, style: TextStyle(fontSize: 15, color: accentOf(context))),
                  ),
              ],
            ).withMotion(context, (a) => a.fadeIn(duration: 280.ms).slideX(begin: -.045, end: 0, duration: 300.ms))
          else
            Column(
              children: [
                const Icon(LucideIcons.circleCheck, size: 35, color: Color(0xff57dabb)).withMotion(context, (a) => a.scale(duration: 360.ms, curve: Curves.easeOutBack)),
                if (_answers.length == episode.turns.length && episode.visit == Visit.cafe) ...[
                  gap,
                  Text(l.journeyCup, style: displayStyle(size: 24, color: Colors.white)),
                  const SizedBox(height: 8),
                  Text(
                    plan.shortMeaningOf(_answers.last.line),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: mutedOf(context)),
                  ),
                ],
              ],
            ),
        ],
      ),
      actions: [
        if (!_responding) ...[
          if (canRecord)
            RecordTake(
              key: ValueKey((_index, target.id)),
              centered: true,
              voiceLocale: plan.voiceLocale,
              check: recorded ? SpeechTarget(expressionId: target.id, chapterKey: plan.mission.chapterKey, missionKey: plan.mission.key) : null,
              report: TakeReport.none,
              onRecordStart: () {
                _stop();
                setState(() => _verify = false);
              },
              onPending: (v) => setState(() => _pending = v),
              onTake: heard,
            ),
          if (_verify) ...[
            Text(
              l.journeyCompare,
              textAlign: TextAlign.center,
              style: TextStyle(color: mutedOf(context)),
            ),
            FilledButton(onPressed: () => _answer(plan, episode, target, ReplyMode.local), child: Text(l.journeyGotIt)),
          ] else if (!_pending)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: () => _type(context, plan, episode),
                    icon: const Icon(LucideIcons.keyboard, size: 18),
                    label: Text(l.callType),
                    style: TextButton.styleFrom(foregroundColor: accentOf(context)),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => _showReplies(context, plan, episode),
                    icon: const Icon(LucideIcons.circleHelp, size: 18),
                    label: Text(l.journeyChoices),
                    style: TextButton.styleFrom(foregroundColor: accentOf(context)),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _WriteReply extends StatefulWidget {
  const _WriteReply({required this.turn});
  final EpisodeTurn turn;
  @override
  State<_WriteReply> createState() => _WriteReplyState();
}

class _WriteReplyState extends State<_WriteReply> {
  final _text = TextEditingController();
  bool _different = false;
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final match = widget.turn.match(_text.text);
    if (match == null) {
      setState(() => _different = true);
      return;
    }
    Navigator.pop(context, match);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.storyModelType),
            const SizedBox(height: 14),
            TextField(
              controller: _text,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: l.callTypeHint,
                errorMaxLines: 3,
                errorText: _different ? l.storyMismatch : null,
                suffixIcon: IconButton(tooltip: l.journeySend, onPressed: _submit, icon: const Icon(LucideIcons.send)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
