import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/ambience.dart';
import '../../core/audio/clip_player.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/backend/narrator.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../call/call_portrait.dart' show roleIn;
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../scenes/scene_ambience.dart';
import 'beginner_lesson.dart';
import 'episode.dart';
import 'story_stage.dart';
import 'story_widgets.dart';
import 'turn_layout.dart';

/// The opening is in the course's instruction language, like the narrator.
/// The dialogue that follows still uses the character's target-language voice.
class MissionStory {
  const MissionStory(this.setting, this.goal, {this.clip});
  final String setting, goal;
  final String? clip;

  static const _cut = {'greet_and_introduce', 'cafe_order_drink', 'market_ask_price', 'ask_directions', 'take_taxi', 'meet_neighbour'};
  static const _tracks = {'russian', 'lingala', 'swahili', 'arabic-moroccan', 'chinese-simplified', 'spanish-latin-american', 'spanish-spain'};

  static MissionStory of(MissionLearnPlan plan, AppLocalizations l, {required bool basics, required bool guided}) {
    final m = plan.mission;
    final track = plan.track.id;
    final key = m.blueprintKey;
    final original = m.sceneNoteIn(plan.source);
    final note = original ?? m.titleIn(plan.source) ?? storyTitle(l, m, plan.source);
    // The second half of these recordings describes the original long
    // exercise (paying, haggling, etc.). Introduce only today's task.
    final short = plan.source == 'fr' && _tracks.contains(track) && _cut.contains(key) && note.contains(' : ');
    final scene = short ? '${note.split(' : ').first}.' : note;
    final goal = basics
        ? switch (key) {
            'cafe_order_drink' => l.taleGoalFirstCafe,
            'ask_directions' => l.taleGoalFirstWay,
            _ => l.taleGoalFirst,
          }
        : switch (key) {
            'cafe_order_drink' => guided ? l.taleGoalCafe : l.taleGoalCafeFull,
            'market_ask_price' => guided ? l.taleGoalMarket : l.taleGoalMarketFull,
            'greet_and_introduce' => guided ? l.taleGoalName : l.storyMeet,
            'ask_directions' => guided ? l.taleGoalWay : l.storyWay,
            'take_taxi' when guided => l.taleGoalTaxi,
            'meet_neighbour' when guided => l.taleGoalNeighbour,
            'buy_ice_cream' when guided => l.taleGoalIce,
            'make_weekend_plans' => l.taleInvite,
            _ => storyTitle(l, m, plan.source),
          };
    return MissionStory(scene, goal, clip: short ? 'assets/sounds/story/$track-$key.mp3' : null);
  }
}

/// The same order as the home card, skipping both rehearsed and completed
/// scenes. Replaying a lesson never rewinds the current journey.
Mission? nextStory(AppState app, Mission current) {
  final path = app.learner.journey;
  final course = app.activeCourse;
  if (path == null || course == null) return null;
  return path.itinerary(course).where((m) => m.key != current.key && !path.visits.contains('episode/${m.key}') && !app.progress.isMissionCompleted(m.key)).firstOrNull;
}

void continueStory(BuildContext context, Mission? next, {required bool sound}) {
  if (next == null) {
    context.go('/');
    return;
  }
  final scene = next.learnerExpressions.isEmpty ? '/learn/${next.key}/scene' : '/episode/${next.key}';
  context.replace(sound || next.learnerExpressions.isEmpty ? scene : '$scene?muted=1');
}

/// Narrative responses never substitute for the independent speech verdict.
/// These lines contain no names supplied by learners and no transcripts.
String? reactionTo(AppLocalizations l, MissionLearnPlan plan, BeginnerLesson lesson, BeginnerTask task) {
  final key = plan.mission.blueprintKey;
  return switch (task) {
    BeginnerTask.hello => switch (key) {
      'cafe_order_drink' => l.taleMenu,
      'ask_directions' => l.taleMap,
      _ => l.taleSmile,
    },
    BeginnerTask.thanks => key == 'cafe_order_drink' ? l.taleMenuReady : l.taleWave,
    BeginnerTask.recognize => null,
    BeginnerTask.word => lesson.tea ? l.taleTeaChosen : l.taleChosen,
    BeginnerTask.combine => l.taleWaiter,
    BeginnerTask.repeat => key == 'market_ask_price' ? l.taleMarket : l.taleRepeat,
    BeginnerTask.askPrice => l.talePrice,
    BeginnerTask.answer => switch (key) {
      'cafe_order_drink' => drinkEnding(l, plan.track.id, tea: lesson.tea),
      'greet_and_introduce' => l.taleMeet,
      'ask_directions' => l.taleWay,
      'take_taxi' => l.taleTaxi,
      'meet_neighbour' => l.taleNeighbour,
      'buy_ice_cream' => l.taleIce,
      _ => null,
    },
  };
}

String drinkEnding(AppLocalizations l, String track, {required bool tea}) {
  if (tea || track == 'swahili') return l.taleTea;
  if (track == 'russian') return l.taleFoam;
  return l.taleDrink;
}

String? conversationEnding(AppLocalizations l, MissionLearnPlan plan, Episode episode, List<StoryReply> replies) {
  if (episode.excerpt) return l.taleFirstExchange;
  final last = replies.last.line;
  return switch (plan.mission.blueprintKey) {
    'cafe_order_drink' => drinkEnding(l, plan.track.id, tea: plan.track.id == 'russian' && replies.first.line.key == 'request_drink_variant_7'),
    'market_ask_price' => last.slotId == 'no_thanks' ? l.taleDecline : l.taleBag,
    'greet_and_introduce' => l.taleMeet,
    'meet_neighbour' => l.taleNeighbour,
    'ask_directions' => l.taleWay,
    'buy_ice_cream' => l.taleIce,
    'take_taxi' => l.taleRide,
    'make_weekend_plans' => last.slotId == 'decline' ? l.taleBusy : l.taleLater,
    'restaurant_order_meal' => l.taleMeal,
    'shop_for_clothes' => l.taleClothes,
    'buy_train_ticket' => l.taleTrain,
    'emergency_ask_help' => l.taleHelp,
    'talk_about_family' => l.taleFamily,
    'describe_your_day' => l.taleDay,
    'talk_about_work' => l.taleWork,
    'talk_about_hobbies' => l.taleHobby,
    'ask_for_advice' => l.taleAdvice,
    'friendly_debate' => l.taleDebate,
    'tell_a_story' => l.taleStory,
    'rent_a_flat' => l.taleHome,
    'post_a_parcel' => l.talePost,
    'return_an_item' => l.taleReturn,
    'see_the_doctor' => l.taleDoctor,
    'join_a_club' => l.taleClub,
    'lost_luggage' => l.taleLuggage,
    _ => null,
  };
}

/// Additional reactions use the existing narrator when available. Never send
/// the learner's own reply, personal data or target-language text for speech.
void narrateReaction(WidgetRef ref, String? text) {
  if (text == null || text.isEmpty) return;
  final voice = readAloudFor(ref);
  if (voice != null) unawaited(voice.narrator.say(text).catchError((Object _) {}));
}

class StoryOpening extends ConsumerStatefulWidget {
  const StoryOpening({super.key, required this.plan, required this.basics, required this.guided, required this.initialSound, required this.enter});
  final MissionLearnPlan plan;
  final bool basics, guided, initialSound;
  final ValueChanged<bool> enter;

  @override
  ConsumerState<StoryOpening> createState() => _StoryOpeningState();
}

class _StoryOpeningState extends ConsumerState<StoryOpening> {
  late final AmbienceController _room;
  late final SpeechService _speech;
  late final ClipPlayer? _clip;
  int _token = 0;
  bool _sound = true, _reading = false;
  MissionLearnPlan get plan => widget.plan;
  MissionStory get _story => MissionStory.of(plan, narrationWords(plan.source) ?? context.l10n, basics: widget.basics, guided: widget.guided);

  @override
  void initState() {
    super.initState();
    _sound = widget.initialSound;
    _speech = ref.read(speechServiceProvider);
    _clip = ref.read(clipPlayerFactoryProvider)?.call();
    _room = AmbienceController(ref.read(ambienceLoopFactoryProvider));
    if (_clip case final player?) _speech.addStopListener(player.stop);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ambience();
      if (_sound && ref.read(appStateProvider).learner.readAloud) _read();
    });
  }

  void _ambience() {
    if (!_sound || !ref.read(appStateProvider).learner.placeSounds) {
      _room.stop();
    } else if (ambienceOf(sceneIdForMission(plan.mission)) case final place?) {
      _room.play(place);
    }
  }

  void _stop() {
    _token++;
    _speech.stop();
    _reading = false;
  }

  Future<void> _read() async {
    _stop();
    final token = _token;
    if (!_sound) {
      _sound = true;
      _ambience();
    }
    setState(() => _reading = true);
    final story = _story;
    try {
      if (story.clip != null && _clip != null) {
        await _clip.play(Uri.base.resolve('assets/${story.clip}').toString());
      } else {
        await narrationReady(ref);
        if (!mounted || token != _token) return;
        await readAloudFor(ref, asked: true)?.narrator.say(story.setting);
      }
    } catch (_) {
      // The setting stays readable without a network connection or audio.
    } finally {
      if (mounted && token == _token) setState(() => _reading = false);
    }
  }

  @override
  void dispose() {
    _token++;
    if (_clip case final player?) {
      _speech.removeStopListener(player.stop);
      player.dispose();
    }
    if (_reading) _speech.stop();
    _room.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final l = context.l10n;
    final story = _story;
    final course = app.activeCourse!;
    final number = app.learner.journey!.itinerary(course).indexWhere((m) => m.key == plan.mission.key) + 1;
    final name = partnerName(plan);
    final role = roleIn(app.content, plan.character?.key, '', plan.source);
    final chapter = app.content.chapterOf(plan.mission)?.titleIn(plan.source);
    final heading = widget.basics ? l.firstBasicsTitle : storyTitle(l, plan.mission, plan.source);
    final canRead = story.clip != null && _clip != null || ref.watch(narratorProvider) != null;
    final height = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical;
    final small = height < 690;
    final tight = height < 610 || story.setting.length > 190;
    final gap = SizedBox(
      height: tight
          ? 9
          : small
          ? 14
          : 21,
    );
    final ink = inkOf(context);
    final accent = accentOf(context);
    return Scaffold(
      backgroundColor: paperOf(context),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 570),
            child: Column(
              children: [
                StoryHeader(
                  title: heading,
                  exit: () => context.go('/'),
                  sound: _sound,
                  toggle: () {
                    if (_sound) {
                      setState(() {
                        _stop();
                        _sound = false;
                      });
                      _ambience();
                    } else {
                      _read();
                    }
                  },
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20),
                    child: TurnLayout(
                      top: true,
                      content: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 5),
                          StoryStage(
                            plan: plan,
                            height:
                                (height *
                                        (tight
                                            ? .275
                                            : small
                                            ? .31
                                            : .36))
                                    .clamp(105.0, 300.0),
                          ),
                          gap,
                          if (chapter != null)
                            Text(
                              (widget.basics ? chapter : '${l.storyAct(number)}  /  $chapter').toUpperCase(),
                              style: eyebrowStyle(accent, size: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Expanded(
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    name.isEmpty ? storyTitle(l, plan.mission, plan.source) : name,
                                    style: displayStyle(size: small ? 25 : 31, color: ink),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              if (canRead)
                                IconButton.filledTonal(
                                  tooltip: _reading ? l.taleStop : l.taleListen,
                                  style: IconButton.styleFrom(backgroundColor: lilacOf(context), foregroundColor: accent),
                                  onPressed: _reading ? () => setState(_stop) : _read,
                                  icon: AnimatedSwitcher(
                                    duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
                                    child: Icon(_reading ? LucideIcons.square : LucideIcons.audioLines, key: ValueKey(_reading), size: 20),
                                  ),
                                ),
                            ],
                          ),
                          if (name.isNotEmpty && role.isNotEmpty && !tight)
                            Text(
                              role,
                              style: TextStyle(color: mutedOf(context), fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                          SizedBox(height: small ? 5 : 12),
                          Text(
                            story.setting,
                            style: TextStyle(color: ink, fontSize: small ? 16 : 18, height: 1.38),
                          ).withMotion(context, (a) => a.fadeIn(duration: 340.ms).slideY(begin: .08, end: 0)),
                          gap,
                          StoryCard(
                            padding: small ? 12 : 17,
                            selected: true,
                            child: Row(
                              children: [
                                StoryBadge(storyIcon(plan.mission), warm: true),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(l.taleMission, style: displayStyle(size: 16, color: accent)),
                                      const SizedBox(height: 3),
                                      Text(
                                        story.goal,
                                        style: TextStyle(fontSize: small ? 14 : 16, color: ink, height: 1.25),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ).withMotion(context, (a) => a.fadeIn(delay: 180.ms, duration: 320.ms).slideY(begin: .12, end: 0)),
                        ],
                      ),
                      actions: [
                        LearnPrimaryButton(
                          label: l.briefingEnter,
                          icon: LucideIcons.arrowRight,
                          color: storyPurple,
                          onPressed: () {
                            _stop();
                            _room.stop();
                            widget.enter(_sound);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class NextSceneLabel extends StatelessWidget {
  const NextSceneLabel({super.key, required this.mission, required this.source});
  final Mission mission;
  final String source;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Text(
      '${l.taleNext} · ${storyTitle(l, mission, source)}',
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 14, color: mutedOf(context), fontWeight: FontWeight.w600),
    );
  }
}
