import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/ambience.dart';
import '../../core/backend/narrator.dart';
import '../../core/audio/clip_player.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/backend/server_voice.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/learning/srs.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../characters/clay_face.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import '../scenes/scene_ambience.dart';
import 'beginner_lesson.dart';
import 'drink.dart';
import 'mission_story.dart';
import 'meaning_check.dart';
import 'episode.dart';
import 'story_stage.dart';
import 'story_widgets.dart';
import 'turn_layout.dart';
import 'write_reply.dart';

/// A first encounter is a rehearsal. The prompt and response stay in view.
/// Short recordings are checked against the short model, never a longer line.
class BeginnerScreen extends ConsumerStatefulWidget {
  const BeginnerScreen({super.key, required this.plan, this.practice = false, this.basics, this.initialSound = true, this.rehearsed = false});
  final bool rehearsed;
  final bool initialSound;
  final MissionLearnPlan plan;
  final BeginnerLesson? basics;
  final bool practice;
  @override
  ConsumerState<BeginnerScreen> createState() => _BeginnerScreenState();
}

class _BeginnerScreenState extends ConsumerState<BeginnerScreen> {
  late BeginnerLesson _lesson;
  final _checks = LessonSpeech();
  // How each model of this lesson enters spaced review once the lesson ends.
  final _ratings = <String, ReviewRating>{};
  // What reaching the end of this lesson has just earned, for its last screen.
  EpisodeCredit? _earned;
  bool _deferred = false;
  TakeOutcome? _outcome;
  bool get _verified => _outcome == TakeOutcome.understood;
  bool get _retry => _outcome != null && !_verified;
  late final SpeechService _speech;
  late final AmbienceController _room;
  late final ClipPlayer? _player;
  late int _index;
  int _token = 0;
  bool get _basics => widget.basics != null;
  bool _hint = false;
  bool _done = false, _pending = false, _sound = true, _talking = false, _recall = false;
  MissionLearnPlan get _plan => widget.plan;
  BeginnerStep get _step => _lesson.steps[_index];
  bool get _last => _index == _lesson.steps.length - 1;
  Expression get _current => _done ? (_step.reply ?? _step.model) : (_step.cue ?? _step.model);

  @override
  void initState() {
    super.initState();
    _sound = widget.initialSound;
    final path = ref.read(appStateProvider).learner.journey!;
    final tea = path.visits.where((id) => id.startsWith('first/${_plan.mission.key}/')).lastOrNull?.contains('/tea/') ?? false;
    _lesson = widget.basics ?? BeginnerLesson.of(_plan, tea: tea)!;
    final finished = path.visits.contains('first/${_plan.mission.key}/done');
    _recall = widget.practice && finished;
    _index = _recall || widget.rehearsed ? _lesson.steps.length - 1 : _lesson.resume(path);
    _speech = ref.read(speechServiceProvider);
    _room = AmbienceController(ref.read(ambienceLoopFactoryProvider));
    _player = ref.read(clipPlayerFactoryProvider)?.call();
    if (_player case final player?) _speech.addStopListener(player.stop);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ambience();
      _play(_current);
    });
  }

  void _ambience() {
    if (!_sound || !ref.read(appStateProvider).learner.placeSounds) {
      _room.stop();
    } else if (ambienceOf(sceneIdForMission(_plan.mission)) case final place?) {
      _room.play(place);
    }
  }

  void _stop() {
    _token++;
    _speech.stop();
    if (_talking) setState(() => _talking = false);
  }

  Future<void> _play(Expression line, {bool slow = false, bool replay = false}) async {
    _stop();
    if (!_sound) {
      if (!replay) return;
      setState(() => _sound = true);
      _ambience();
    }
    final token = _token;
    final file = BeginnerLesson.assetOf(line);
    try {
      if (file != null) {
        // These excerpts live in the app bundle, even with an older public course index.
        await _player?.play(bundledClipUrl(file), rate: slow ? .55 : .88);
      } else {
        final voice = await ref.read(lineVoiceProvider(_plan.voiceLocale).future);
        if (!mounted || token != _token || !voice.canSay(expressionId: line.id)) return;
        setState(() => _talking = !line.byLearner);
        await voice.say(text: line.text, expressionId: line.id, slow: slow);
      }
    } finally {
      if (mounted && token == _token && _talking) setState(() => _talking = false);
    }
  }

  @override
  void dispose() {
    _token++;
    _speech.stop();
    if (_player case final player?) {
      _speech.removeStopListener(player.stop);
      player.dispose();
    }
    _room.stop();
    super.dispose();
  }

  String? get _reaction => _retry ? null : reactionTo(narrationWords(_plan.source) ?? context.l10n, _plan, _lesson, _step.task);

  /// The lesson reached its end: its models enter spaced review and the visit earns its XP. A model stays in view
  /// while it is practised, so it starts as hard unless it was just said from memory and understood.
  void _credit() {
    final earned = ref.read(appStateProvider.notifier).completeEpisode(_lesson.missionKey, {
      for (final step in _lesson.steps) step.model.id: _ratings[step.model.id] ?? ReviewRating.hard,
    });
    setState(() => _earned = earned);
  }

  void _finish() {
    if (_done) return;
    _stop();
    _checks.stage(ref, _plan.mission);
    _ratings[_step.model.id] = _recall && _verified ? ReviewRating.good : ReviewRating.hard;
    final ended = _last;
    setState(() {
      _done = true;
      _pending = false;
      _recall = false;
    });
    final path = ref.read(appStateProvider).learner.journey;
    if (path != null) {
      final id = _step.model.id;
      final updated = _verified && path.support.contains(id) ? path.selfCheck(id, matched: true) : path;
      ref.read(appStateProvider.notifier).setJourney(_lesson.finishStep(updated, _index));
    }
    if (ended) _credit();
    if (_step.reply case final line?) {
      _play(line);
    } else if (_sound) {
      narrateReaction(ref, _reaction);
    }
  }

  void _moveOn() {
    // Skip an identical model if this rehearsal and the in-context
    // prompt would otherwise require another attempt at the same line.
    final id = _step.model.id;
    final path = ref.read(appStateProvider).learner.journey;
    if (path == null) return;
    final supported = path.observe(id, withoutHelp: false);
    var index = _index;
    while (index + 1 < _lesson.steps.length && _lesson.steps[index + 1].model.id == id) {
      index++;
    }
    _checks.stage(ref, _plan.mission);
    _ratings[id] = ReviewRating.hard;
    ref.read(appStateProvider.notifier).setJourney(_lesson.finishStep(supported, index));
    if (index + 1 < _lesson.steps.length) {
      _start(index + 1);
    } else {
      _credit();
      _stop();
      setState(() {
        _index = index;
        _outcome = TakeOutcome.notUnderstood;
        _deferred = true;
        _done = true;
        _pending = false;
        _recall = false;
      });
    }
  }

  void _start(int index, {bool? tea, bool recall = false}) {
    setState(() {
      if (tea != null) {
        _checks.reset();
        _lesson = widget.basics ?? BeginnerLesson.of(_plan, tea: tea)!;
      }
      _index = index;
      _deferred = false;
      _outcome = null;
      _hint = false;
      _done = false;
      _pending = false;
      _recall = recall;
      _earned = null;
    });
    _play(_current);
  }

  Future<void> _type(BuildContext context) async {
    final answer = await showModalBottomSheet<Expression>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => WriteReply(turn: EpisodeTurn(_step.cue, _step.model)),
    );
    if (mounted && answer != null) {
      _outcome = null;
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final voice = ref.watch(lineVoiceProvider(_plan.voiceLocale)).asData?.value;
    for (final line in [_current, _step.model, if (!_last) _lesson.steps[_index + 1].model]) {
      final file = BeginnerLesson.assetOf(line);
      if (file != null) {
        prepareClip(_player, bundledClipUrl(file));
      } else {
        voice?.prepareRecording(line.id);
      }
    }
    bool canHear(Expression line) => BeginnerLesson.assetOf(line) != null ? _player != null : voice?.canSay(expressionId: line.id) ?? false;
    final l = context.l10n;
    final name = partnerName(_plan, app.scriptDisplay);
    final script = narrationWords(_plan.source) ?? l;
    final key = _plan.mission.blueprintKey;
    final reaction = _done ? _reaction : null;
    final next = _done && _last && !_basics ? nextStory(app, _plan.mission) : null;
    final step = _step;
    final model = step.model;
    final quiz = step.task == BeginnerTask.recognize;
    final coffee = !_basics && _plan.mission.blueprintKey == 'cafe_order_drink';
    final price = !_basics && _plan.mission.blueprintKey == 'market_ask_price';
    final dark = _last;
    final canRecord = ref.watch(takeRecorderFactoryProvider) != null && !app.progress.quietMissions.contains(_plan.mission.key);
    final title = switch (step.task) {
      BeginnerTask.hello || BeginnerTask.thanks => l.firstBasicsTitle,
      BeginnerTask.recognize => l.firstListen,
      BeginnerTask.word => l.firstWord,
      BeginnerTask.combine => l.firstShort,
      BeginnerTask.repeat => storyTitle(l, _plan.mission, _plan.source),
      _ => name.isEmpty ? l.firstUse : l.firstPartner(name),
    };
    final guide = switch (step.task) {
      BeginnerTask.hello => switch (key) {
        'cafe_order_drink' => script.taleSeat,
        'ask_directions' => script.taleHelloWay,
        _ => l.firstHello,
      },
      BeginnerTask.thanks => switch (key) {
        'cafe_order_drink' => script.taleThanksMenu,
        'ask_directions' => script.taleThanksWay,
        _ => l.firstThanks,
      },
      BeginnerTask.recognize => l.firstMeaning,
      BeginnerTask.word => _plan.track.id == 'russian' ? (_lesson.tea ? script.taleOrderTea : script.taleOrderCoffee) : script.taleOrderWord,
      BeginnerTask.combine => switch (_plan.track.id) {
        'chinese-simplified' || 'arabic-moroccan' => l.firstCup,
        'spanish-spain' => l.firstMilk,
        _ => l.firstOneMore,
      },
      BeginnerTask.repeat => switch (model.slotId) {
        'my_name' => l.firstSayName,
        'excuse_me' => l.firstExcuse,
        'where_is' => l.firstWhere,
        _ => l.firstRepeat,
      },
      BeginnerTask.askPrice => l.firstAsk,
      BeginnerTask.answer => coffee ? script.taleQuestion : l.firstThen,
    };
    final result = _deferred
        ? l.reviewReady
        : quiz
        ? l.firstBasicsWhat
        : coffee
        ? l.storyOrderDone
        : price
        ? l.firstPriceDone
        : l.storyWin;
    final other = _deferred ? null : (_done ? step.reply : step.cue);
    final height = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical;
    final small = height < 705;
    final compact = height < 660 && (other != null || (_done && !quiz && _last) || (!_done && step.task == BeginnerTask.word));
    final gap = compact
        ? 4.0
        : small
        ? 8.0
        : 14.0;
    final stage = compact
        ? 74.0
        : _done && _last
        ? (height * (other == null && !small ? .22 : .15)).clamp(78.0, 190.0)
        : (height * (other == null ? (small ? .24 : .28) : (small ? .17 : .23))).clamp(80.0, 233.0);
    void home() => context.go('/');
    void advance() {
      if (!_last) {
        _start(_index + 1);
      } else if (_basics) {
        _stop();
        context.replace('/episode/${_plan.mission.key}?continued=1${_sound ? '' : '&muted=1'}');
      } else {
        _stop();
        continueStory(context, next, sound: _sound);
      }
    }

    Widget content(BuildContext context) {
      final check = !_done && !_basics && !_recall && !quiz && !_lesson.steps.take(_index).any((s) => s.model.id == model.id)
          ? prepareExpression(context, ref, _plan, model, ready: () => _play(_current))
          : null;
      final choiceAvailable = _plan.track.id == 'russian' && (step.task == BeginnerTask.word || widget.rehearsed && coffee && _last);
      final muted = mutedOf(context);
      final ink = inkOf(context);
      final accent = accentOf(context);
      final font = small || model.text.length > 32
          ? 22.0
          : model.text.length <= 10
          ? 34.0
          : 27.0;
      return Scaffold(
        backgroundColor: paperOf(context),
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: dark ? storyNight : null),
          child: SafeArea(
            child: Column(
              children: [
                StoryHeader(
                  title: title,
                  exit: home,
                  sound: _sound,
                  ambience: _ambience,
                  step: _index + 1,
                  total: _lesson.steps.length,
                  toggle: () {
                    setState(() => _sound = !_sound);
                    _ambience();
                    _play(_current);
                  },
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20),
                    child: check ?? TurnLayout(
                      top: true,
                      content: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(height: gap),
                          StoryStage(
                            plan: _plan,
                            height: stage,
                            speaking: _talking,
                            night: dark,
                            greet: _index == 0,
                            cue: _retry
                                ? ClayCue(ClayReaction.puzzled, _index)
                                : _done
                                ? ClayCue(ClayReaction.pleased, _index)
                                : null,
                            prop: coffee
                                ? Transform.scale(
                                    key: ValueKey((_lesson.tea, _index, _done)),
                                    scale: _done && _last ? 1.2 : 1,
                                    alignment: Alignment.bottomCenter,
                                    child: Drink(large: false, iced: false, milk: !_lesson.tea && _plan.track.id != 'swahili', sugar: false),
                                  )
                                : null,
                          ),
                          SizedBox(height: gap),
                          if (_done && _last) ...[
                            Text(
                              result,
                              textAlign: TextAlign.center,
                              style: displayStyle(size: small ? 21 : 26, color: ink),
                            ),
                            SizedBox(height: gap),
                          ],
                          if (reaction != null && (!small || other == null)) ...[
                            Text(
                              reaction,
                              key: ValueKey(reaction),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: small ? 14 : 16, height: 1.3, color: ink, fontWeight: FontWeight.w500),
                            ).withMotion(context, (a) => a.fadeIn(duration: 240.ms).slideY(begin: .15, end: 0)),
                            SizedBox(height: gap),
                          ],
                          if (other != null) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    style: TextStyle(fontWeight: FontWeight.w700, color: accent, fontSize: 15),
                                  ),
                                ),
                                if (canHear(other)) ...[
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: l.storyAgain,
                                    onPressed: () => _play(other, replay: true),
                                    icon: const Icon(LucideIcons.volume2, size: 19),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: l.listenSlowly,
                                    onPressed: () => _play(other, slow: true, replay: true),
                                    icon: const Icon(LucideIcons.snail, size: 19),
                                  ),
                                ],
                              ],
                            ),
                            TargetText(expression: other, track: _plan.track, fontSize: small ? 17 : 21, color: ink),
                            Text(
                              _plan.shortMeaningOf(other).replaceAll(' ?', '\u00a0?'),
                              style: TextStyle(fontSize: small ? 13 : 15, color: muted),
                            ),
                            SizedBox(height: gap),
                          ],
                          Container(
                            key: ValueKey((model.id, _index, _done, _recall)),
                            padding: EdgeInsets.fromLTRB(
                              14,
                              compact
                                  ? 5
                                  : small
                                  ? 11
                                  : 16,
                              14,
                              compact
                                  ? 4
                                  : small
                                  ? 8
                                  : 14,
                            ),
                            decoration: BoxDecoration(
                              color: dark ? lilacOf(context) : app.colors.surface,
                              border: Border.all(color: dark ? Colors.white12 : app.colors.border),
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: const [BoxShadow(color: Color(0x0e1b1451), offset: Offset(0, 3), blurRadius: 1)],
                            ),
                            child: Column(
                              children: [
                                if (_done)
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(_retry ? LucideIcons.micOff : LucideIcons.circleCheck, size: 18, color: _retry ? muted : const Color(0xff11b596)),
                                      const SizedBox(width: 7),
                                      Flexible(
                                        child: Text(
                                          _verified
                                              ? l.verdictUnderstood
                                              : _retry
                                              ? (_outcome == TakeOutcome.notUnderstood ? l.speechNeedsWork : l.speechOnDevice)
                                              : quiz
                                              ? l.firstCorrect
                                              : _last
                                              ? l.missionYourReply
                                              : step.task == BeginnerTask.word
                                              ? l.firstNext
                                              : l.firstPractised,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(color: accent, fontWeight: FontWeight.w600, fontSize: 14),
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  Text(
                                    _outcome == TakeOutcome.notUnderstood
                                        ? (step.task == BeginnerTask.word ? script.taleRetryWord : script.taleRetry)
                                        : _recall
                                        ? l.journeyMemory
                                        : guide,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 15),
                                  ),
                                SizedBox(height: small ? 6 : 11),
                                if (!_recall)
                                  TargetText(
                                    expression: model,
                                    track: _plan.track,
                                    fontSize: compact || (other != null && small) ? 18 : font,
                                    textAlign: TextAlign.center,
                                    color: ink,
                                  ),
                                const SizedBox(height: 4),
                                if (!quiz || _done || _hint)
                                  Text(
                                    quiz && !_done ? l.firstHint : _plan.shortMeaningOf(model),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: small ? 14 : 16, color: muted, height: 1.32),
                                  ),
                                if (_recall)
                                  TextButton.icon(
                                    onPressed: () {
                                      setState(() => _recall = false);
                                      _play(model, replay: true);
                                    },
                                    icon: const Icon(LucideIcons.eye, size: 17),
                                    label: Text(l.storyModel),
                                  )
                                else if (canHear(model) && !(_done && other != null && compact)) ...[
                                  SizedBox(height: small ? 3 : 10),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: StoryAudio((slow) => _play(model, slow: slow, replay: true)),
                                  ),
                                ],
                              ],
                            ),
                          ).withMotion(context, (a) => a.fadeIn(duration: 200.ms).slideY(begin: .08, end: 0, duration: 280.ms)),
                          if (_done && _last)
                            if (_earned case final earned?) Padding(padding: EdgeInsets.only(top: gap), child: EarnedLine(earned)),
                          if (choiceAvailable && !_pending && !_done)
                            TextButton.icon(
                              onPressed: () => _start(widget.rehearsed ? _index : 0, tea: !_lesson.tea),
                              icon: const Icon(LucideIcons.refreshCw, size: 16),
                              label: Text(_lesson.tea ? l.firstCoffee : l.firstTea),
                            ),
                        ],
                      ),
                      actions: [
                        if (_done) ...[
                          if (_last && !_basics)
                            TextButton.icon(
                              onPressed: () {
                                _stop();
                                context.replace('/episode/${_plan.mission.key}?full=1&continued=1${_sound ? '' : '&muted=1'}');
                              },
                              icon: const Icon(LucideIcons.messagesSquare, size: 18),
                              label: Text(l.firstDialogue),
                              style: TextButton.styleFrom(foregroundColor: accent),
                            ),
                          LearnPrimaryButton(
                            label: switch (step.task) {
                              BeginnerTask.hello => l.firstToThanks,
                              BeginnerTask.thanks => l.firstCheck,
                              BeginnerTask.recognize => storyTitle(l, _plan.mission, _plan.source),
                              BeginnerTask.word => l.firstTry,
                              _ =>
                                _last
                                    ? continuationLabel(l, next, _plan.source)
                                    : _index + 2 < _lesson.steps.length
                                    ? l.next
                                    : l.firstTryReal,
                            },
                            color: storyPurple,
                            icon: LucideIcons.arrowRight,
                            onPressed: advance,
                          ),
                          TextButton.icon(
                            onPressed: () => quiz ? _start(0) : _start(_index, recall: _last),
                            icon: const Icon(LucideIcons.rotateCcw, size: 16),
                            label: Text(
                              quiz
                                  ? l.firstReview
                                  : _last
                                  ? l.firstMemory
                                  : l.firstAgain,
                            ),
                            style: TextButton.styleFrom(foregroundColor: accent),
                          ),
                        ] else if (quiz) ...[
                          for (final option in _lesson.steps.take(2).toList().reversed)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(52),
                                  side: BorderSide(color: accent),
                                  foregroundColor: ink,
                                  backgroundColor: lilacOf(context),
                                ),
                                onPressed: () {
                                  if (option.model.id == model.id) {
                                    _finish();
                                  } else {
                                    setState(() => _hint = true);
                                    _play(model, slow: true);
                                  }
                                },
                                child: Text(_plan.shortMeaningOf(option.model), textAlign: TextAlign.center),
                              ),
                            ),
                        ] else ...[
                          if (canRecord)
                            RecordTake(
                              key: ValueKey((model.id, _index)),
                              centered: true,
                              check: lessonTarget(model, _plan.mission, app.content),
                              lesson: _checks,
                              onAttemptLimit: _moveOn,
                              voiceLocale: _plan.voiceLocale,
                              onRecordStart: () {
                                _stop();
                                if (_retry) setState(() => _outcome = null);
                              },
                              onPending: (v) => setState(() => _pending = v),
                              onTake: (outcome) {
                                _outcome = outcome;
                                if (_verified) {
                                  _finish();
                                } else {
                                  setState(() => _recall = false);
                                }
                              },
                            ),
                          if (!_pending)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: [
                                  TextButton(
                                    onPressed: _finish,
                                    style: TextButton.styleFrom(foregroundColor: accent),
                                    child: Text(_retry ? l.speechSkip : l.firstNoMic),
                                  ),
                                  if (!model.personal && model.slotId != 'my_name') StoryKeyboard(() => _type(context)),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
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
            child: Builder(builder: content),
          )
        : content(context);
  }
}
