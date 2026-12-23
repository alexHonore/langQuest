import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/content/romanize.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';

const storyPurple = Color(0xff6754ea);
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

class StoryHeader extends ConsumerWidget {
  const StoryHeader({super.key, required this.title, required this.exit, required this.sound, required this.toggle, required this.ambience, this.step, this.total = 4});
  final int total;
  final String title;
  final bool sound;
  final VoidCallback exit, toggle, ambience;
  final int? step;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final background = ref.watch(appStateProvider.select((s) => s.learner.placeSounds));
    return Column(
      children: [
        Row(
          children: [
            IconButton(tooltip: l.close, onPressed: exit, icon: const Icon(LucideIcons.x, size: 21)),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: inkOf(context), fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: background ? l.ambienceOff : l.ambienceOn,
              onPressed: () {
                ref.read(appStateProvider.notifier).setPlaceSounds(!background);
                ambience();
              },
              icon: Icon(background ? LucideIcons.waves : LucideIcons.earOff, size: 20),
            ),
            IconButton(tooltip: sound ? l.storyMute : l.storyUnmute, onPressed: toggle, icon: Icon(sound ? LucideIcons.volume2 : LucideIcons.volumeX, size: 21)),
          ],
        ),
        if (step != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
            child: Row(
              children: [
                for (int i = 0; i < total; i++)
                  Expanded(
                    child: AnimatedContainer(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      height: 6,
                      duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: i < step! ? const Color(0xff13ae8c) : const Color(0xffdedbed)),
                    ),
                  ),
              ],
            ),
          ),
      ],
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

class StoryKeyboard extends ConsumerWidget {
  const StoryKeyboard(this.onPressed, {super.key});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = context.l10n.callType;
    final icon = Icon(LucideIcons.keyboard, size: 21, color: accentOf(context));
    if (ref.watch(appStateProvider.select((s) => s.useLessonIcons))) {
      return IconButton(tooltip: label, icon: icon, onPressed: onPressed);
    }
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: accentOf(context)),
      icon: icon,
      label: Text(label),
      onPressed: onPressed,
    );
  }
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

/// What finishing an episode has just earned, in one quiet line ("+15 XP · 2 phrases added to your reviews"). It
/// takes no room when nothing was earned: a replay the same day, or a run read off the model with no new phrase.
class EarnedLine extends StatelessWidget {
  const EarnedLine(this.earned, {super.key});
  final EpisodeCredit earned;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final xp = earned.xp > 0 ? l.episodeEarnedXp(earned.xp) : null;
    final phrases = earned.newCards > 0 ? l.episodeEarnedPhrases(earned.newCards) : null;
    if (xp == null && phrases == null) return const SizedBox.shrink();
    final warm = nightOf(context) ? const Color(0xffffc978) : LangQuestColors.of(context).amberText;
    return Semantics(
      container: true,
      label: [?xp, ?phrases].join(', '),
      excludeSemantics: true,
      child: Row(
        key: const ValueKey('episode-earned'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.sparkles, size: 16, color: warm),
          const SizedBox(width: 7),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  if (xp != null) TextSpan(text: xp, style: TextStyle(color: warm, fontWeight: FontWeight.w700)),
                  if (xp != null && phrases != null) const TextSpan(text: ' · '),
                  if (phrases != null) TextSpan(text: phrases),
                ],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, height: 1.3, color: mutedOf(context)),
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
