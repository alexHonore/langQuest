import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/ambience.dart';
import '../../core/backend/server_voice.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/learning/journey.dart';
import '../../core/learning/srs.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/typography.dart';
import '../../core/theme/script_fonts.dart';
import '../../l10n/l10n.dart';
import '../characters/clay_face.dart';
import '../characters/clay_look.dart';
import '../learn/learn_content.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import '../scenes/scene_ambience.dart';
import 'drink.dart';
import 'encounter.dart';
import 'episode.dart';
import 'reply_goal.dart';
import 'reply_match.dart';
import 'episode_cards.dart';
import 'mission_story.dart';
import 'meaning_check.dart';
import '../../core/backend/narrator.dart';
import 'story_stage.dart';
import 'story_widgets.dart';
import 'turn_layout.dart';
import 'write_reply.dart';
import 'word_lesson.dart';
import 'lesson_practice.dart';
import 'beginner_screen.dart';
import 'beginner_lesson.dart';
import 'story_next.dart';

enum _Beat { meet, model, respond, recap }

class EpisodeScreen extends ConsumerStatefulWidget {
  const EpisodeScreen({
    super.key,
    required this.missionKey,
    this.byEar = false,
    this.full = false,
    this.basics = false,
    this.continued = false,
    this.muted = false,
  });
  final String missionKey;
  final bool byEar, full, basics, continued, muted;
  @override
  ConsumerState<EpisodeScreen> createState() => _EpisodeEntryState();
}

class _EpisodeEntryState extends ConsumerState<EpisodeScreen> {
  bool? _enteredWithSound;

  /// The conversation was already held when this screen opened: it comes back to be said from memory. Decided
  /// once, on arrival: the last reply of a first conversation marks it held before its ending is shown.
  bool? _again;

  @override
  Widget build(BuildContext context) {
    final missionKey = widget.missionKey;
    final path = ref.watch(appStateProvider.select((s) => s.learner.journey));
    final plan = ref.watch(learnPlanProvider(missionKey));
    if (plan == null || plan.exchanges.isEmpty) return const MissionUnavailable();
    final basics = widget.basics && path != null ? BeginnerLesson.foundations(ref.watch(appStateProvider).activeCourse!) : null;
    final guided = basics != null || (!widget.full && path != null && path.guidedOpening(plan.mission));
    // A checkpoint and a by-ear drill both resume at the line itself. So does a conversation that comes back: its
    // scene was set the first time.
    final resume = guided && path != null && path.started(basics?.missionKey ?? missionKey);
    final again = _again ??= widget.full && path != null && path.talked(missionKey) && conversationAfter(plan, path) != null;
    if (resume || widget.byEar || widget.continued || again) _enteredWithSound ??= !widget.muted;
    if (_enteredWithSound == null && path != null) {
      return StoryOpening(
        plan: plan,
        basics: basics != null,
        guided: guided,
        initialSound: !widget.muted,
        enter: (on) => setState(() => _enteredWithSound = on),
      );
    }
    final sound = _enteredWithSound ?? !widget.muted;
    final player = guided
        ? BeginnerScreen(plan: plan, basics: basics, practice: widget.byEar, initialSound: sound)
        : _EpisodePlayer(
            missionKey: missionKey,
            byEar: widget.byEar,
            initialSound: sound,
            complete: widget.full || (path != null && path.level.index >= StartingLevel.conversational.index),
            conversation: widget.full && path != null && conversationAfter(plan, path) != null,
            again: again,
          );
    // A test of memory: the words of the scene are not gone over again just before it.
    if (again) return player;
    return WordLesson(
      key: ValueKey((missionKey, basics != null, widget.full)),
      missionKey: missionKey,
      basics: basics != null,
      full: widget.full,
      sound: sound,
      scene: basics != null ? PracticeScene.foundations : guided ? PracticeScene.guided : widget.full ? PracticeScene.full : PracticeScene.short,
      prepared: guided && basics == null
          ? BeginnerScreen(plan: plan, practice: widget.byEar, initialSound: sound, rehearsed: true)
          : null,
      child: player,
    );
  }
}

class _EpisodePlayer extends ConsumerStatefulWidget {
  const _EpisodePlayer({
    required this.missionKey,
    required this.initialSound,
    required this.complete,
    this.conversation = false,
    this.again = false,
    this.byEar = false,
  });
  final bool initialSound, complete;

  /// The scene's whole conversation, played as the step that follows its short scene: it earns its own credit.
  final bool conversation;

  /// That conversation, held on an earlier visit, comes back to be said from memory: it starts at once, no reply
  /// shows its model first, and its first time through counts as a step of the route.
  final bool again;
  final String missionKey;
  final bool byEar;
  @override
  ConsumerState<_EpisodePlayer> createState() => _EpisodeScreenState();
}

class _EpisodeScreenState extends ConsumerState<_EpisodePlayer> {
  late final AmbienceController _ambience;
  late final SpeechService _speech;
  late _Beat _beat;

  /// The steps that come before the first reply in this run: meeting the person and hearing the model, or none when
  /// the conversation starts at once (by ear, an expert, a second try).
  int _lead = 2;
  final _answers = <StoryReply>[];
  // How each reply of this run enters spaced review once the episode ends.
  final _ratings = <String, ReviewRating>{};
  // What finishing this run has just earned, for the recap.
  EpisodeCredit? _earned;
  final _checks = LessonSpeech();
  LessonReview? _report;
  ReplyMode? _verified;
  int _index = 0, _sequence = 0, _reaction = 0;
  bool _responding = false, _speaking = false, _sound = true, _hint = false, _translated = false, _helped = false, _pending = false, _verify = false;
  bool _retry = false, _starter = false;
  bool get _byEar => widget.byEar || _retry;
  Expression? _selected;
  ClayCue? _cue;

  @override
  void initState() {
    super.initState();
    _sound = widget.initialSound;
    _ambience = AmbienceController(ref.read(ambienceLoopFactoryProvider));
    _speech = ref.read(speechServiceProvider);
    final direct = ref.read(appStateProvider).learner.journey?.startsInDialogue ?? false;
    _beat = widget.byEar || direct || widget.again ? _Beat.respond : _Beat.meet;
    if (_beat == _Beat.respond) _lead = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final plan = ref.read(learnPlanProvider(widget.missionKey));
      if (plan == null) return;
      _room(plan);
      final first = Episode.of(plan, complete: widget.complete)!.turns.first;
      if (_beat != _Beat.respond || !_prepares(plan, first.model)) _sayLines(plan, first.cues);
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

  Future<void> _say(MissionLearnPlan plan, Expression? line, {bool slow = false, bool replay = false}) => _sayLines(plan, [?line], slow: slow, replay: replay);

  Future<void> _sayLines(MissionLearnPlan plan, List<Expression> lines, {bool slow = false, bool replay = false}) async {
    _stop();
    if (lines.isEmpty) return;
    if (!_sound) {
      if (!replay) return;
      setState(() => _sound = true);
      _room(plan);
    }
    final token = _sequence;
    final voice = await ref.read(lineVoiceProvider(plan.voiceLocale).future);
    if (!mounted || token != _sequence) return;
    try {
      for (final line in lines) {
        if (!mounted || token != _sequence) return;
        if (line.id.startsWith('visit/') || !voice.canSay(expressionId: line.id)) continue;
        setState(() => _speaking = !line.byLearner);
        await voice.say(text: line.text, expressionId: line.id, slow: slow);
      }
    } finally {
      if (mounted && token == _sequence) setState(() => _speaking = false);
    }
  }

  /// A new line is taught on a card of its own before its turn. Not in a conversation that comes back: each of
  /// its lines was met the first time, and the card would show the reply about to be asked from memory.
  bool _prepares(MissionLearnPlan plan, Expression line) => !widget.again && willPrepare(context, ref, plan, line);

  /// A reply the learner has already said, in a scene or in this one's first lesson, is asked from memory.
  bool _known(Journey path, MissionLearnPlan plan, Expression line) =>
      path.said(line.id) ||
      (path.visits.contains('first/${plan.mission.key}/done') && (BeginnerLesson.of(plan)?.steps.any((step) => step.model.id == line.id) ?? false));

  /// Starts the turn at [_index]. Its model reply is in view the first time the line is met; afterwards it stays
  /// one tap away, and comes back by itself after a take that was not understood.
  void _resetTurn(MissionLearnPlan plan, Episode episode) {
    _chosenReply = null;
    _verified = null;
    final app = ref.read(appStateProvider);
    final path = app.learner.journey;
    final line = _index == 0 ? (_selected ?? episode.turns.first.model) : episode.turns[_index].model;
    final shown = !_byEar && !widget.again && path != null && path.showModel && !_known(path, plan, line);
    _hint = shown && path.isBeginner;
    // A reply of one word, or about the learner, has no first words to show: nothing helps it.
    _starter = shown && path.quickVocabulary && replyStarter(line, app.scriptDisplay) != null;
    _translated = false;
    _helped = _hint || _starter;
    _responding = false;
    _pending = false;
    _verify = false;
  }

  void _practice(MissionLearnPlan plan, Episode episode, {bool retry = false}) {
    setState(() {
      _beat = _Beat.respond;
      _index = 0;
      if (retry) _lead = 0;
      if (retry) _selected = _answers.firstOrNull?.line ?? _selected;
      _answers.clear();
      _ratings.clear();
      _earned = null;
      _report = null;
      _retry = retry;
      _cue = null;
      _resetTurn(plan, episode);
    });
    _room(plan);
    if (!_prepares(plan, _selected ?? episode.turns.first.model)) _sayLines(plan, episode.turns.first.cues);
  }

  Future<void> _answer(MissionLearnPlan plan, Episode episode, Expression line, ReplyMode mode) async {
    if (_responding || _beat != _Beat.respond) return;
    _stop();
    final last = _index == episode.turns.length - 1;
    final deferred = mode == ReplyMode.deferred;
    // Said alone and understood, or written without the model in view, starts as known; anything else comes back sooner.
    _ratings[line.id] = mode == ReplyMode.independent || (mode == ReplyMode.typed && !_helped) ? ReviewRating.good : ReviewRating.hard;
    setState(() {
      _responding = true;
      _answers.add((line: line, mode: mode));
      _cue = deferred ? null : ClayCue(ClayReaction.pleased, ++_reaction);
    });
    final store = ref.read(appStateProvider.notifier);
    final journey = ref.read(appStateProvider).learner.journey;
    if (journey != null) {
      // Matching the model on a keyboard or picking a card is practice.
      // Only server-verified independent speech can fade future support.
      final updated = switch (mode) {
        ReplyMode.independent || ReplyMode.helped || ReplyMode.deferred => journey.observe(line.id, withoutHelp: mode == ReplyMode.independent),
        ReplyMode.local => journey.selfCheck(line.id, matched: true),
        _ => journey,
      };
      // The whole conversation, gone through to its end, is held: the route moves on to the next scene. Gone
      // through again later, it has come back from memory: the route does not bring it back a second time.
      final ended = !last
          ? updated
          : widget.complete
          ? updated.visit('episode/${plan.mission.key}').visit('talk/${plan.mission.key}')
          : updated.visit('episode/${plan.mission.key}');
      store.setJourney(last && widget.again ? ended.visit('again/${plan.mission.key}') : ended);
    }
    // Reading every reply off the model is a look at the scene, not practice: it earns no XP.
    if (last) {
      _earned = store.completeEpisode(
        plan.mission.key,
        {..._ratings},
        silent: _answers.every((reply) => reply.mode == ReplyMode.model),
        conversation: widget.conversation,
        again: widget.again,
      );
    }
    if (last && !episode.excerpt && !_byEar) {
      _report = _checks.finish(ref, plan.mission);
    } else {
      _checks.stage(ref, plan.mission);
    }
    if (!deferred && !context.reduceMotion) await Future<void>.delayed(Duration(milliseconds: last ? 1650 : 760));
    if (!mounted) return;
    setState(() {
      if (last) {
        _beat = _Beat.recap;
      } else {
        _index++;
        _cue = ClayCue(ClayReaction.surprise, ++_reaction);
      }
      _resetTurn(plan, episode);
    });
    if (last) {
      _ambience.stop();
      if (episode.farewell.isNotEmpty) {
        _sayLines(plan, episode.farewell);
      } else if (_sound) {
        narrateReaction(ref, conversationEnding(narrationWords(plan.source) ?? context.l10n, plan, episode, _answers));
      }
    } else {
      if (!_prepares(plan, episode.turns[_index].model)) _sayLines(plan, episode.turns[_index].cues);
    }
  }

  Future<void> _type(BuildContext context, MissionLearnPlan plan, Episode episode, String goal, Expression target, bool flexible) async {
    final answer = await showModalBottomSheet<Expression>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => WriteReply(turn: episode.turns[_index], goal: goal, flexible: flexible ? plan : null, target: target),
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
    final milk =
        track == 'russian' && !swapped ||
        track == 'chinese-simplified' && !swapped ||
        const ['swahili', 'arabic-moroccan', 'spanish-spain'].contains(track) && !other;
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
    final episode = Episode.of(plan, complete: widget.complete);
    if (episode == null) return const MissionUnavailable();
    final voice = ref.watch(lineVoiceProvider(plan.voiceLocale)).asData?.value;
    final l = context.l10n;
    final next = _beat == _Beat.recap ? nextStory(app, plan.mission) : null;
    // After a short scene comes its whole conversation, until it has been held once.
    final path = app.learner.journey;
    final ahead = _beat == _Beat.recap && !widget.complete && path != null && !path.talked(plan.mission.key) && conversationAfter(plan, path) != null;
    final turn = episode.turns[_index];
    final question = turn.question;
    final model = _index == 0 ? (_selected ?? turn.model) : turn.model;
    final target = turn.replies.where((line) => line.id == _chosenReply?.id).firstOrNull ?? model;
    for (final line in [model, target, ...turn.cues, if (_index + 1 < episode.turns.length) ...episode.turns[_index + 1].cues].take(5)) {
      voice?.prepareRecording(line.id);
    }
    bool recorded(Expression line) => !line.id.startsWith('visit/') && (voice?.canSay(expressionId: line.id) ?? false);
    final dark = _beat == _Beat.respond || _beat == _Beat.recap;
    final place = sceneTitle(l, sceneIdForMission(plan.mission));
    final name = plan.characterName.isEmpty ? place : partnerName(plan, app.scriptDisplay);
    final task = storyTitle(l, plan.mission, plan.source);
    final title = switch (_beat) {
      _Beat.meet => episode.visit == Visit.cafe ? l.storyAt(name) : task,
      _Beat.model => task,
      _Beat.respond => name == place ? place : '$name · $place',
      _Beat.recap => l.journeySummary,
    };

    void home() => context.go('/');
    void sound() {
      setState(() => _sound = !_sound);
      _room(plan);
      if (!_sound) {
        _stop();
      } else if (_beat == _Beat.recap) {
        if (episode.farewell.isNotEmpty) {
          _sayLines(plan, episode.farewell);
        } else {
          narrateReaction(ref, conversationEnding(narrationWords(plan.source) ?? l, plan, episode, _answers));
        }
      } else {
        _sayLines(plan, _beat == _Beat.model ? [model] : turn.cues);
      }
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
          script: app.scriptDisplay,
          replies: _answers,
          report: _report,
          earned: _earned,
          streak: app.streak(ref.read(clockProvider)()),
          retry: () => _practice(plan, episode, retry: true),
          next: next,
          number: switch (next == null ? -1 : (app.learner.journey?.itinerary(app.activeCourse!).indexOf(next) ?? -1)) {
            < 0 => null,
            final place => place + 1,
          },
          nextLook: switch (next == null ? null : app.content.characterOf(next)) {
            null => null,
            final who => lookOf(who, trackId: plan.track.id),
          },
          fullDialogue: !episode.excerpt && !ahead
              ? null
              : () {
                  _stop();
                  context.replace('/episode/${plan.mission.key}?full=1&continued=1${_sound ? '' : '&muted=1'}');
                },
          talk: ahead,
          farewell: episode.farewell.isEmpty ? null : () => _sayLines(plan, episode.farewell, replay: true),
          home: () {
            _stop();
            continueStory(context, next, sound: _sound);
          },
        ),
      };
      return Scaffold(
        backgroundColor: paperOf(context),
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: dark ? storyNight : null),
          child: SafeArea(
            child: Column(
              children: [
                StoryHeader(
                  title: title,
                  ended: _beat == _Beat.recap,
                  // One line of progress for the whole episode: what comes before the replies, then one step a reply.
                  step: dark ? _lead + _index + 1 : _beat.index + 1,
                  total: _lead + episode.turns.length,
                  exit: home,
                  sound: _sound,
                  ambience: () => _room(plan),
                  toggle: sound,
                ),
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
    if (!widget.again && !_responding && !_pending && _verified == null) {
      final check = prepareExpression(
        context,
        ref,
        plan,
        target,
        previewed: _index == 0 && !_byEar,
        ready: () {
          _helped = true;
          _sayLines(plan, turn.cues);
        },
      );
      if (check != null) return check;
    }
    final line = turn.question;
    final expert = app.learner.journey?.directConversation == true;
    final path = app.learner.journey;
    final flexible = path?.startsInDialogue == true;
    final goal = replyGoal(narrationWords(plan.source) ?? l, plan, target, expert: expert);
    final starter = replyStarter(target, app.scriptDisplay);
    final showStarter = _starter && starter != null && !_hint && !_verify && !_translated && _verified == null;
    final previous = _answers.lastOrNull?.mode == ReplyMode.deferred ? null : _answers.lastOrNull?.line;
    final small = height < 720;
    final gap = SizedBox(
      height: flexible || showStarter
          ? (small ? 5.0 : 10.0)
          : small
          ? 8.0
          : 16.0,
    );
    final compact = height < 660 && (flexible || showStarter || _hint || _verify || _translated);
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

    void heard(TakeOutcome outcome) {
      switch (outcome) {
        case TakeOutcome.understood:
          // Give the learner time to read the verdict and listen back.
          setState(() {
            _verified = _helped || !recorded ? ReplyMode.helped : ReplyMode.independent;
            _cue = ClayCue(ClayReaction.pleased, ++_reaction);
          });
        case TakeOutcome.notUnderstood:
          setState(() {
            _cue = ClayCue(ClayReaction.puzzled, ++_reaction);
            _helped = true;
            if (flexible && !_starter && starter != null && !_hint) {
              _starter = true;
            } else {
              _hint = true;
            }
            _translated = false;
          });
        case TakeOutcome.recorded || TakeOutcome.unchecked:
          setState(() => _verify = true);
      }
    }

    void help() {
      setState(() {
        if (flexible && starter != null && !_hint) {
          _starter = !_starter;
        } else {
          _hint = !_hint;
          _starter = false;
        }
        _translated = false;
        _helped = true;
      });
      if (_hint) _say(plan, target);
    }

    // The two other ways to answer: in writing, or by picking one of the replies.
    final write = StorySideButton(icon: LucideIcons.keyboard, label: l.writeShort, hint: l.callType, onPressed: () => _type(context, plan, episode, goal, target, flexible));
    final answers = StorySideButton(icon: LucideIcons.circleHelp, label: l.choicesShort, hint: l.journeyChoices, onPressed: () => _showReplies(context, plan, episode));
    return TurnLayout(
      top: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          StoryStage(plan: plan, height: stage, speaking: _speaking, cue: _cue, greet: false, night: true, prop: _prop(plan, episode)),
          gap,
          // Expert replies can use different wording. Don't quote the
          // reference line back to the learner as their own words.
          if (!flexible && !showStarter && previous != null && !compact && !(small && (_hint || _verify || _translated))) ...[
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                key: ValueKey(previous.id),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(
                  color: Color(0xff4a4166),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(4),
                  ),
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
                if (line != null) StorySpeaker(partnerName(plan, app.scriptDisplay).toUpperCase(), ai: voice?.aiFor(line.id) ?? false),
                SizedBox(height: small ? 6 : 11),
                for (final before in turn.leadIn) TargetText(expression: before, track: plan.track, fontSize: font - 3, color: Colors.white),
                if (line != null) TargetText(expression: line, track: plan.track, fontSize: font, color: Colors.white),
                if (_translated && !_verify && line != null) ...[
                  const SizedBox(height: 5),
                  Text(turn.cues.map(plan.shortMeaningOf).join(' '), style: TextStyle(color: mutedOf(context), fontSize: 16)),
                ],
                if (!_verify && !_hint && _verified == null) ...[
                  gap,
                  Semantics(
                    liveRegion: true,
                    label: l.responseAim,
                    child: Container(
                      key: const ValueKey('reply-goal'),
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: small ? 8 : 12),
                      decoration: BoxDecoration(color: lilacOf(context), borderRadius: BorderRadius.circular(16)),
                      child: Row(
                        children: [
                          Icon(LucideIcons.messageCircleReply, size: 19, color: accentOf(context)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              goal,
                              style: TextStyle(fontSize: small ? 15 : 17, height: 1.25, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                gap,
                if (!_verify)
                  FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        if (line != null && (voice?.canSay(expressionId: line.id) ?? false)) ...[
                          StoryChip(LucideIcons.rotateCcw, l.storyAgain, () => _sayLines(plan, turn.cues, replay: true), audio: true),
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
                if (showStarter)
                  Row(
                    key: const ValueKey('reply-starter'),
                    children: [
                      Expanded(
                        child: Semantics(
                          label: l.responseStarter,
                          child: Text(
                            starter,
                            style: TextStyle(
                              color: accentOf(context),
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                              fontFamilyFallback: fontFallbackFor(plan.track),
                            ),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _hint = true;
                            _starter = false;
                            _helped = true;
                          });
                          _say(plan, target);
                        },
                        child: Text(l.journeyReveal, style: TextStyle(color: accentOf(context))),
                      ),
                    ],
                  )
                else if (_hint || _verify) ...[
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
                ] else if (_index > 0 && turn.other != null && !_pending && _verified == null && !_byEar && !_translated && height >= 690)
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
                  ),
              ],
            ).withMotion(context, (a) => a.fadeIn(duration: 280.ms).slideX(begin: -.045, end: 0, duration: 300.ms))
          else
            Column(
              children: [
                const Icon(
                  LucideIcons.circleCheck,
                  size: 35,
                  color: Color(0xff57dabb),
                ).withMotion(context, (a) => a.scale(duration: 360.ms, curve: Curves.easeOutBack)),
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
              // The other ways to answer stand beside the microphone until a take is being judged.
              leading: _verified == null && !_verify ? write : null,
              trailing: _verified == null && !_verify ? answers : null,
              check: lessonTarget(target, plan.mission, app.content),
              isEquivalent: flexible ? (heard) => acceptsParaphrase(plan, target, heard) : null,
              onEquivalent: () => setState(() {
                _verified = ReplyMode.local;
                _cue = ClayCue(ClayReaction.pleased, ++_reaction);
              }),
              lesson: _checks,
              onAttemptLimit: () => _answer(plan, episode, target, ReplyMode.deferred),
              onRecordStart: () {
                _stop();
                setState(() {
                  _verify = false;
                  _verified = null;
                });
              },
              onPending: (v) => setState(() => _pending = v),
              onTake: heard,
            ),
          if (_verified case final mode?)
            LearnPrimaryButton(label: l.next, icon: LucideIcons.arrowRight, color: storyPurple, onPressed: () => _answer(plan, episode, target, mode))
          else if (_verify) ...[
            Text(
              l.journeyCompare,
              textAlign: TextAlign.center,
              style: TextStyle(color: mutedOf(context)),
            ),
            LearnPrimaryButton(label: l.journeyGotIt, icon: LucideIcons.check, color: storyPurple, onPressed: () => _answer(plan, episode, target, ReplyMode.local)),
          ] else if (!canRecord)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [write, const SizedBox(width: 18), answers]),
            ),
        ],
      ],
    );
  }
}
