import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/content/romanize.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/theme/glass.dart';
import '../../l10n/l10n.dart';
import '../characters/clay_face.dart';
import '../characters/clay_look.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import '../scenes/animated_scene.dart';
import 'hold_button.dart';

const storyPurple = Color(0xff6754ea);
const storyGreen = Color(0xff35c98a);
const storyNight = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xff29243f), Color(0xff322b4a), Color(0xff1a162c)], stops: [0, .33, 1]);
bool nightOf(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
Color inkOf(BuildContext context) => nightOf(context) ? Colors.white : const Color(0xff201d38);
Color accentOf(BuildContext context) => nightOf(context) ? const Color(0xffc9beff) : const Color(0xff5945e5);
Color lilacOf(BuildContext context) => nightOf(context) ? const Color(0x18ffffff) : const Color(0xffeeebff);
Color paperOf(BuildContext context) => nightOf(context) ? LangQuestColors.dark.background : const Color(0xfff7f6fc);
Color mutedOf(BuildContext context) => nightOf(context) ? const Color(0xffd3cfe2) : const Color(0xff605c79);

String? sceneCity(AppLocalizations l, String track, String blueprint) {
  if (blueprint != 'cafe_order_drink' && blueprint != 'market_ask_price') return null;
  return switch (track) {
    'russian' => l.storyCityMoscow,
    'lingala' => 'Kinshasa',
    'spanish-latin-american' => 'Bogotá',
    'spanish-spain' => 'Madrid',
    'chinese-simplified' => l.storyCityBeijing,
    'arabic-moroccan' => 'Casablanca',
    'swahili' => blueprint == 'market_ask_price' ? 'Mombasa' : 'Dar es Salaam',
    _ => null,
  };
}

/// Who is met in the scene, in the letters the learner reads: « Дмитрий » is « Dmitriy » while Latin letters lead.
String partnerName(MissionLearnPlan plan, [ScriptDisplay display = ScriptDisplay.latinFirst]) {
  final name = plan.characterName;
  if (!display.latinLeads) return name;
  return switch (name) {
    '李明' => 'Lǐ Míng',
    '李芳' => 'Lǐ Fāng',
    _ => romanize(name),
  };
}

/// The name of a scene's whole conversation: who it is held with, in the letters the learner reads.
String talkTitle(AppLocalizations l, MissionLearnPlan plan, [ScriptDisplay display = ScriptDisplay.latinFirst]) {
  final name = partnerName(plan, display);
  return name.isEmpty ? l.storyLesson : l.talkWith(name);
}

String storyTitle(AppLocalizations l, Mission mission, String source) => switch (mission.blueprintKey) {
  'cafe_order_drink' => l.storyCafe,
  'market_ask_price' => l.storyMarket,
  'greet_and_introduce' => l.storyMeet,
  'ask_directions' => l.storyWay,
  _ => mission.titleIn(source) ?? l.journeyStart,
};

String storyGoal(AppLocalizations l, MissionLearnPlan plan) => switch (plan.mission.blueprintKey) {
  'cafe_order_drink' => l.storyListenPlan,
  'market_ask_price' => l.storyMarketPlan,
  'greet_and_introduce' => l.storySmallTalk,
  'make_weekend_plans' => l.journeyInvite,
  _ => plan.mission.sceneNoteIn(plan.source) ?? l.storyStart,
};

IconData storyIcon(Mission mission) => switch (mission.blueprintKey) {
  'cafe_order_drink' => LucideIcons.coffee,
  'market_ask_price' => LucideIcons.shoppingBasket,
  'ask_directions' => LucideIcons.map,
  'make_weekend_plans' => LucideIcons.calendarDays,
  _ => LucideIcons.messagesSquare,
};

/// The top of every story screen: leave, how far along, and the sound. The title is shown where there are no steps
/// to draw (the opening); with steps it is read out with them, and the scene itself says where the learner is.
class StoryHeader extends StatelessWidget {
  const StoryHeader({super.key, required this.title, required this.exit, required this.sound, required this.toggle, required this.ambience, this.step, this.total = 4, this.ended = false});
  final int total;
  final String title;
  final bool sound;

  /// The episode is over: the way out is all that is left to show.
  final bool ended;
  final VoidCallback exit, toggle, ambience;

  /// The step being done, from 1: the ones before it are drawn as done.
  final int? step;

  /// The voices and the place: one switch for all the sound of the episode, one for the background of the place.
  void _options(BuildContext context) {
    var on = sound;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => Consumer(
          builder: (context, ref, _) {
            final l = context.l10n;
            final background = ref.watch(appStateProvider.select((s) => s.learner.placeSounds));
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Semantics(
                        header: true,
                        child: Text(l.storySoundAll, style: displayStyle(size: 20, color: inkOf(context))),
                      ),
                    ),
                    SwitchListTile(
                      key: const ValueKey('story-sound'),
                      secondary: Icon(on ? LucideIcons.volume2 : LucideIcons.volumeX),
                      title: Text(l.storySound),
                      value: on,
                      onChanged: (_) {
                        set(() => on = !on);
                        toggle();
                      },
                    ),
                    // The place is heard under the voices: with the sound off there is nothing to choose.
                    if (on)
                      SwitchListTile(
                        key: const ValueKey('story-ambience'),
                        secondary: const Icon(LucideIcons.waves),
                        title: Text(l.placeSoundsSetting),
                        value: background,
                        onChanged: (value) {
                          ref.read(appStateProvider.notifier).setPlaceSounds(value);
                          ambience();
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ink = inkOf(context);
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
        child: Row(
          children: [
            IconButton(tooltip: l.close, onPressed: exit, icon: Icon(LucideIcons.x, size: 22, color: ink)),
            if (ended)
              const Spacer()
            else ...[
              Expanded(
                child: switch (step) {
                  null => Text(
                    title,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  final step => StorySteps(step: step, total: total, label: '$title. ${l.storyStepOf(step.clamp(1, total), total)}'),
                },
              ),
              // Muted, the button says so at a glance: the learner who forgot sees why nobody speaks.
              IconButton(
                tooltip: l.storySound,
                onPressed: () => _options(context),
                icon: Icon(sound ? LucideIcons.slidersHorizontal : LucideIcons.volumeX, size: 21, color: ink),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Where the learner is, as one line: a segment for each step (green once done, purple for the one being done),
/// or a single bar when there are too many steps for segments to be told apart. [label] is what a screen reader
/// says instead.
class StorySteps extends StatelessWidget {
  const StorySteps({super.key, required this.step, required this.total, required this.label});

  /// The step being done, from 1.
  final int step;
  final int total;
  final String label;

  /// More steps than this are drawn as one bar.
  static const most = 10;

  @override
  Widget build(BuildContext context) {
    final ahead = nightOf(context) ? const Color(0x29ffffff) : const Color(0xffe4e1f0);
    final pace = context.reduceMotion ? Duration.zero : const Duration(milliseconds: 300);
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: total > most
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SizedBox(
                      height: 6,
                      child: ColoredBox(
                        color: ahead,
                        child: AnimatedFractionallySizedBox(
                          duration: pace,
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: (step / total).clamp(0.0, 1.0),
                          child: const DecoratedBox(
                            decoration: BoxDecoration(color: storyPurple, borderRadius: BorderRadius.all(Radius.circular(3))),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : Row(
                  children: [
                    for (int i = 0; i < total; i++)
                      Expanded(
                        child: AnimatedContainer(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          height: 6,
                          duration: pace,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(3),
                            color: i < step - 1
                                ? storyGreen
                                : i == step - 1
                                ? storyPurple
                                : ahead,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class StoryCard extends StatelessWidget {
  const StoryCard({super.key, required this.child, this.padding = 18, this.selected = false});
  final Widget child;
  final double padding;
  final bool selected;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(padding),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: selected ? lilacOf(context) : LangQuestColors.of(context).surface,
      boxShadow: const [BoxShadow(offset: Offset(0, 3), color: Color(0x10211b52), blurRadius: 1)],
      borderRadius: BorderRadius.circular(padding > 10 ? 22 : 18),
      border: Border.all(
        width: selected ? 2 : 1,
        color: selected
            ? storyPurple
            : nightOf(context)
            ? Colors.white12
            : const Color(0xffe1deef),
      ),
    ),
    child: child,
  );
}

class StoryChip extends ConsumerWidget {
  const StoryChip(this.icon, this.label, this.tap, {super.key, this.audio = false});
  final bool audio;
  final IconData icon;
  final String label;
  final VoidCallback? tap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (audio && ref.watch(appStateProvider.select((s) => s.useLessonIcons))) {
      return IconButton(
        tooltip: label,
        icon: Icon(icon, size: 21),
        onPressed: tap,
        style: IconButton.styleFrom(minimumSize: const Size.square(48), foregroundColor: nightOf(context) ? Colors.white : accentOf(context), backgroundColor: lilacOf(context)),
      );
    }
    return TextButton.icon(
      style: TextButton.styleFrom(
        minimumSize: const Size(38, 42),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        backgroundColor: lilacOf(context),
        foregroundColor: nightOf(context) ? Colors.white : accentOf(context),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: Icon(icon, size: 17),
      label: Text(label),
      onPressed: tap,
    );
  }
}

class StorySpeaker extends StatelessWidget {
  const StorySpeaker(this.name, {this.ai = false, super.key});
  final String name;
  final bool ai;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          name,
          style: TextStyle(color: accentOf(context), fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      if (ai) ...[
        Icon(LucideIcons.audioLines, size: 15, color: mutedOf(context)),
        const SizedBox(width: 7),
        Text(context.l10n.storyVoice, style: TextStyle(fontSize: 13, color: mutedOf(context))),
      ],
    ],
  );
}

class StoryAudio extends StatelessWidget {
  const StoryAudio(this.say, {super.key, this.center = false});
  final void Function(bool slow) say;
  final bool center;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 9,
    alignment: center ? WrapAlignment.center : WrapAlignment.start,
    children: [
      StoryChip(center ? LucideIcons.volume2 : LucideIcons.rotateCcw, center ? context.l10n.storyListen : context.l10n.storyAgain, () => say(false), audio: true),
      StoryChip(LucideIcons.snail, context.l10n.listenSlowly, () => say(true), audio: true),
    ],
  );
}

class StoryDialogue extends StatelessWidget {
  const StoryDialogue({super.key, required this.plan, required this.line, required this.name, this.say, this.ai = false});
  final MissionLearnPlan plan;
  final Expression line;
  final String name;
  final bool ai;
  final void Function(bool slow)? say;
  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).height < 710;
    return StoryCard(
      padding: small ? 13 : 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StorySpeaker(name, ai: ai),
          SizedBox(height: small ? 6 : 12),
          TargetText(expression: line, track: plan.track, fontSize: small || line.text.length > 48 ? 22 : 27, color: inkOf(context)),
          SizedBox(height: small ? 4 : 8),
          Text(
            plan.shortMeaningOf(line),
            style: TextStyle(color: mutedOf(context), height: 1.35, fontSize: small ? 14 : 16),
          ),
          if (say != null) ...[SizedBox(height: small ? 6 : 13), StoryAudio(say!)],
        ],
      ),
    );
  }
}

/// What finishing an episode has just earned, as chips: the XP, the phrases that joined the reviews and, where the
/// screen gives it, the days in a row. It takes no room when nothing was earned: a replay the same day, or a run read
/// off the model with no new phrase.
class EarnedLine extends StatelessWidget {
  const EarnedLine(this.earned, {super.key, this.streak = 0});
  final EpisodeCredit earned;

  /// Days in a row, this one included (0: not shown).
  final int streak;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (earned.xp <= 0 && earned.newCards <= 0) return const SizedBox.shrink();
    final night = nightOf(context);
    final warm = (fill: night ? const Color(0x29ffac45) : const Color(0xfffff3e0), ink: night ? const Color(0xffffc277) : const Color(0xff9a5a00));
    final cool = (fill: night ? const Color(0x2ea99dff) : const Color(0xffeeebff), ink: night ? const Color(0xffb9afff) : const Color(0xff5443d9));
    // What is shown, and what a screen reader says for it.
    final chips = [
      if (earned.xp > 0) (icon: LucideIcons.sparkles, text: l.episodeEarnedXp(earned.xp), said: l.episodeEarnedXp(earned.xp), look: warm),
      if (earned.newCards > 0) (icon: LucideIcons.layers, text: l.episodeEarnedShort(earned.newCards), said: l.episodeEarnedPhrases(earned.newCards), look: cool),
      if (streak > 0) (icon: LucideIcons.flame, text: l.streakShort(streak), said: l.streakDays(streak), look: warm),
    ];
    // On a narrow phone the three sit closer, to stay on one line.
    final tight = MediaQuery.sizeOf(context).width < 360;
    return Semantics(
      container: true,
      label: [for (final chip in chips) chip.said].join(', '),
      excludeSemantics: true,
      child: Wrap(
        key: const ValueKey('episode-earned'),
        alignment: WrapAlignment.center,
        spacing: tight ? 6 : 8,
        runSpacing: 8,
        children: [
          for (final chip in chips)
            Container(
              height: 36,
              padding: EdgeInsets.symmetric(horizontal: tight ? 9 : 12),
              decoration: BoxDecoration(color: chip.look.fill, borderRadius: BorderRadius.circular(18)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(chip.icon, size: 16, color: chip.look.ink),
                  SizedBox(width: tight ? 5 : 6),
                  Text(chip.text, style: displayStyle(size: 15, color: chip.look.ink, letterSpacing: 0)),
                ],
              ),
            ),
        ],
      ),
    ).withMotion(context, (a) => a.fadeIn(delay: 250.ms, duration: 320.ms));
  }
}

class StoryBadge extends StatelessWidget {
  const StoryBadge(this.icon, {this.primary = false, this.warm = false, super.key});
  final IconData icon;
  final bool primary, warm;
  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    decoration: BoxDecoration(
      color: primary
          ? storyPurple
          : warm
          ? const Color(0xffffebd2)
          : lilacOf(context),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Icon(
      icon,
      size: 22,
      color: primary
          ? Colors.white
          : warm
          ? const Color(0xffac531d)
          : accentOf(context),
    ),
  );
}

class StoryTip extends StatelessWidget {
  const StoryTip(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: lilacOf(context)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(LucideIcons.lightbulb, color: accentOf(context), size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: TextStyle(color: nightOf(context) ? Colors.white : const Color(0xff504777), height: 1.42, fontSize: 15)),
        ),
      ],
    ),
  );
}

/// Melo with a few words in a bubble beside it: a title and, under it, one short line. The caller draws it only
/// while the mascot is on: without Melo there is nobody to say them.
class MeloBubble extends StatelessWidget {
  const MeloBubble({
    super.key,
    required this.title,
    this.line,
    this.state = MeloState.welcome,
    this.trackId,
    this.size = 108,
    this.lift = 20,
    this.titleLines = 1,
    this.quiet = false,
    this.bubbleKey,
  });

  final String title;
  final String? line;
  final MeloState state;
  final String? trackId;

  /// Melo's height, and how far above the ground the bubble floats.
  final double size, lift;
  final int titleLines;

  /// A hint in passing, in small letters, instead of a greeting.
  final bool quiet;
  final Key? bubbleKey;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ExcludeSemantics(
          child: MeloWidget(state: state, courseTrackId: trackId, size: size),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Container(
            key: bubbleKey,
            margin: EdgeInsets.only(bottom: lift),
            padding: quiet ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10) : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.border),
              borderRadius: const BorderRadiusDirectional.only(
                topStart: Radius.circular(20),
                topEnd: Radius.circular(20),
                bottomEnd: Radius.circular(20),
                bottomStart: Radius.circular(6),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: titleLines,
                  overflow: TextOverflow.ellipsis,
                  style: quiet ? TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.3, color: colors.textSecondary) : displayStyle(size: 18, color: inkOf(context)),
                ),
                if (line case final line?) ...[
                  const SizedBox(height: 2),
                  Text(
                    line,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: mutedOf(context)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// How a step went, for [MeloSays]: a success, one more try, or a step done with nothing checked.
enum StoryTone { good, again, plain }

/// Melo says how the step went, in a few words. Green is for a success, coral for one more try, lilac for a step
/// done with nothing checked: the colour never claims more than what was checked.
class MeloSays extends StatelessWidget {
  const MeloSays(this.text, {super.key, this.tone = StoryTone.good, this.trackId, this.small = false});
  final String text;
  final StoryTone tone;
  final String? trackId;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final night = nightOf(context);
    // "One more try" is the app's coral everywhere: here, under a reply at the end, and on the review grades.
    final coral = LangQuestColors.of(context);
    final (fill, ink, icon, mood) = switch (tone) {
      StoryTone.good => (night ? const Color(0x2935c98a) : const Color(0xffe4f6ec), night ? const Color(0xff8be6bd) : const Color(0xff157a52), LucideIcons.check, MeloState.happy),
      StoryTone.again => (coral.errorSoft, coral.error, LucideIcons.rotateCcw, MeloState.thinking),
      StoryTone.plain => (lilacOf(context), accentOf(context), LucideIcons.micOff, MeloState.companion),
    };
    return Semantics(
      container: true,
      liveRegion: true,
      label: text,
      excludeSemantics: true,
      child: Row(
        children: [
          MeloWidget(state: mood, courseTrackId: trackId, size: small ? 58 : 84),
          const SizedBox(width: 6),
          Flexible(
            child: Container(
              padding: EdgeInsets.fromLTRB(14, small ? 9 : 12, 18, small ? 9 : 12),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                  bottomLeft: Radius.circular(6),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: small ? 19 : 22, color: ink),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(text, style: displayStyle(size: small ? 17 : 19, color: ink, bold: false, height: 1.2)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ).withMotion(context, (a) => a.fadeIn(duration: 220.ms).slideY(begin: .12, end: 0, duration: 280.ms));
  }
}

/// A round control beside the microphone, with its name in a word under it ("Write", "No mic"). [hint] is its full
/// name: what a screen reader says, and what a long press shows.
class StorySideButton extends StatelessWidget {
  const StorySideButton({super.key, required this.icon, required this.label, required this.hint, required this.onPressed, this.primary = false});
  final IconData icon;
  final String label, hint;
  final VoidCallback onPressed;

  /// The way forward, in purple: after a take nobody could check, going on is as good a choice as saying it again.
  final bool primary;

  static const width = 76.0;
  static const disc = HoldButton.beside;

  @override
  Widget build(BuildContext context) {
    final night = nightOf(context);
    return Semantics(
      container: true,
      button: true,
      label: hint,
      onTap: onPressed,
      excludeSemantics: true,
      child: Tooltip(
        message: hint,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: disc,
                  height: disc,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: primary
                        ? storyPurple
                        : night
                        ? const Color(0xff34304e)
                        : const Color(0xffeeebff),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: primary
                        ? Colors.white
                        : night
                        ? const Color(0xfff4f2ff)
                        : const Color(0xff5443d9),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: primary ? FontWeight.w700 : FontWeight.w500,
                    color: primary
                        ? inkOf(context)
                        : night
                        ? const Color(0xffc4c0da)
                        : const Color(0xff4e4a66),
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

/// The bottom of a story screen: the one purple button, always in the same place, and beside it a square one that
/// goes back over the step (or the episode) where there is something to go back over.
class StoryForward extends StatelessWidget {
  const StoryForward({super.key, required this.label, required this.onPressed, this.icon = LucideIcons.arrowRight, this.back, this.backLabel, this.backIcon = LucideIcons.rotateCcw});
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// The square button: what it does, and its name for a screen reader and a long press.
  final VoidCallback? back;
  final String? backLabel;
  final IconData backIcon;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (back != null) ...[
        StorySquare(key: const ValueKey('story-back'), icon: backIcon, label: backLabel, onPressed: back),
        const SizedBox(width: 12),
      ],
      Expanded(
        child: TactileButton(key: const ValueKey('story-forward'), label: label, icon: icon, color: storyPurple, height: 60, onPressed: onPressed),
      ),
    ],
  );
}

/// The square button that stands before the purple one: the other thing to do here, as an icon. Its name is for a
/// screen reader and a long press.
class StorySquare extends StatelessWidget {
  const StorySquare({super.key, required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String? label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final night = nightOf(context);
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(56),
        foregroundColor: night ? const Color(0xfff4f2ff) : const Color(0xff5443d9),
        backgroundColor: night ? const Color(0xff221f37) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(width: 1.5, color: night ? const Color(0xff37334f) : const Color(0xffe4e1f0)),
        ),
      ),
    );
  }
}

/// What the learner said, as their side of the exchange: on the right, in the course's purple.
class SaidBubble extends StatelessWidget {
  const SaidBubble(this.line, {super.key, required this.track, this.fontSize = 17});
  final Expression line;
  final CourseTrackInfo track;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: const BoxDecoration(
          color: storyPurple,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(6),
          ),
        ),
        child: TargetText(expression: line, track: track, fontSize: fontSize, color: Colors.white, underColor: Colors.white),
      ),
    ),
  );
}

/// How a reply was said, in two or three words under its bubble: green for said alone and understood, coral for
/// one to say again, plain for the rest (written, read off the model, not checked).
class SaidNote extends StatelessWidget {
  const SaidNote(this.text, {super.key, required this.icon, this.tone = StoryTone.plain});
  final String text;
  final IconData icon;
  final StoryTone tone;

  @override
  Widget build(BuildContext context) {
    final night = nightOf(context);
    final color = switch (tone) {
      StoryTone.good => night ? const Color(0xff6fe0b4) : const Color(0xff157a52),
      StoryTone.again => LangQuestColors.of(context).error,
      StoryTone.plain => mutedOf(context),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 4, right: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the other person said, as their side of the exchange: their face, the lines, what they mean, and a button
/// to hear them again where there is a voice for them.
class HeardBubble extends StatelessWidget {
  const HeardBubble({super.key, required this.plan, required this.lines, this.say, this.slowly = false, this.face = true, this.fontSize = 16.5});
  final MissionLearnPlan plan;
  final List<Expression> lines;

  /// Says the lines again (slowly when asked): null where there is no voice for them.
  final void Function(bool slow)? say;

  /// Offers the slow voice too: for a line the learner has to understand to answer it.
  final bool slowly;

  /// Shows who speaks: off under a scene where the person already stands.
  final bool face;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final night = nightOf(context);
    final look = face ? plan.characterLook : null;
    final sound = IconButton.styleFrom(
      fixedSize: const Size.square(44),
      foregroundColor: night ? const Color(0xfff4f2ff) : const Color(0xff5443d9),
      backgroundColor: night ? const Color(0xff34304e) : const Color(0xffeeebff),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (look != null) ...[ExcludeSemantics(child: ClayFace(look: look, size: 44, idle: false)), const SizedBox(width: 8)],
        Flexible(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            decoration: BoxDecoration(
              color: night ? const Color(0xff221f37) : Colors.white,
              border: Border.all(color: night ? const Color(0xff37334f) : const Color(0xffe4e1f0)),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(20),
                bottomLeft: Radius.circular(6),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final line in lines) ...[
                        TargetText(expression: line, track: plan.track, fontSize: fontSize, color: inkOf(context)),
                        Text(
                          plan.shortMeaningOf(line).replaceAll(' ?', '\u00a0?'),
                          style: TextStyle(fontSize: 13.5, height: 1.3, color: mutedOf(context)),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (say case final say?) ...[
                  IconButton(tooltip: context.l10n.storyAgain, onPressed: () => say(false), icon: const Icon(LucideIcons.volume2, size: 20), style: sound),
                  if (slowly) IconButton(tooltip: context.l10n.listenSlowly, onPressed: () => say(true), icon: const Icon(LucideIcons.snail, size: 20), style: sound),
                ] else
                  const SizedBox(width: 6),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The episode that comes next, named on the end screen so that the purple button can just say "Continue".
class NextCard extends StatelessWidget {
  const NextCard({super.key, required this.mission, required this.title, this.number, this.look});
  final Mission mission;
  final String title;

  /// Its place on the learner's route, from 1 (null: not said).
  final int? number;
  final ClayLook? look;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final night = nightOf(context);
    final overline = number == null ? l.nextOnly : l.nextUp(number!);
    return Semantics(
      container: true,
      label: '$overline. $title',
      excludeSemantics: true,
      child: Container(
        key: const ValueKey('story-next'),
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: BoxDecoration(
          color: night ? const Color(0xff221f37) : Colors.white,
          border: Border.all(color: night ? const Color(0xff37334f) : const Color(0xffe4e1f0)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            RepaintBoundary(
              child: AnimatedSceneWidget(sceneId: sceneIdForMission(mission), height: 48, width: 48, radius: 12, animate: false, showTitle: false, showTimeToggle: false),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(overline.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: eyebrowStyle(mutedOf(context), size: 11.5)),
                  const SizedBox(height: 2),
                  // Two lines on a narrow phone: the name of the person to talk with is never cut.
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, height: 1.2, fontWeight: FontWeight.w600, color: inkOf(context)),
                  ),
                ],
              ),
            ),
            if (look != null) ...[const SizedBox(width: 8), ClayFace(look: look!, size: 34, idle: false)],
          ],
        ),
      ),
    );
  }
}

/// One way to go on, as a large tile of a sheet.
class StoryWay extends StatelessWidget {
  const StoryWay({super.key, required this.icon, required this.label, required this.onTap, this.warm = false});

  final IconData icon;
  final String label;
  final bool warm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: warm ? colors.warning : colors.border, width: warm ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: warm ? colors.warningSoft : lilacOf(context)),
                  child: Icon(icon, size: 22, color: warm ? colors.amberText : accentOf(context)),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, height: 1.2, fontWeight: FontWeight.w600, color: inkOf(context)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What one tile of [storyWays] is: [onTap] runs once the sheet has closed.
typedef StoryWayOf = ({Key? key, IconData icon, String label, bool warm, VoidCallback onTap});

/// A few ways to go on, as large tiles in a sheet: how to replay a played scene, what to go back over at the end of
/// an episode. [note] is a warm line under the title (a scene with a phrase to say again).
void storyWays(BuildContext context, {required String title, String? note, required List<StoryWayOf> ways}) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) {
      final colors = LangQuestColors.of(sheet);
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: displayStyle(size: 20, color: inkOf(sheet), letterSpacing: -.3)),
              ),
              if (note != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(LucideIcons.history, size: 15, color: colors.amberText),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        note,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: colors.amberText),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, way) in ways.indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                        child: StoryWay(
                          key: way.key,
                          icon: way.icon,
                          label: way.label,
                          warm: way.warm,
                          onTap: () {
                            Navigator.pop(sheet);
                            way.onTap();
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
