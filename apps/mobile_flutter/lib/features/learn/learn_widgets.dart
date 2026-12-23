import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/backend/narrator.dart';
import '../../core/backend/server_voice.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/script_fonts.dart';
import '../../l10n/l10n.dart';
import '../characters/clay_face.dart';
import '../characters/clay_look.dart';
import '../scenes/scene_models.dart';
import 'learn_logic.dart';

/// A BCP-47 tag (`es-ES`, `es-419`, `ar`, `zh-Hant-HK`) as a [Locale].
Locale localeFromTag(String tag) {
  final parts = tag.split(RegExp('[-_]'));
  String? script;
  String? region;
  for (final part in parts.skip(1)) {
    if (part.length == 4 && int.tryParse(part) == null) {
      script = '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}';
    } else if (part.length == 2 || (part.length == 3 && int.tryParse(part) != null)) {
      region = part.toUpperCase();
    }
  }
  return Locale.fromSubtags(languageCode: parts.first.toLowerCase(), scriptCode: script, countryCode: region);
}

/// The locale of a course's phrases (`es-ES`, `ja-JP`, `ar-MA`): picks the font for characters that differ by language.
Locale contentLocaleOf(CourseTrackInfo track) => localeFromTag(track.defaultLocale);

/// The language of a course's phrases for assistive technology: screen readers switch to that language's voice
/// instead of reading a phrase with the interface language's rules. Language only (`ja`, not `ja-JP`): the web
/// engine writes the locale into the `lang` attribute with an underscore (`ja_JP`), which is not a language tag.
Locale contentLanguageOf(CourseTrackInfo track) => Locale(localeFromTag(track.defaultLocale).languageCode);

/// The painted scene for a blueprint situation (`cafe`, `market`, `directions`, …).
SceneId sceneIdForSituation(String situation) => switch (situation) {
  'cafe' => SceneId.cafe,
  'market' || 'shopping' => SceneId.market,
  'restaurant' => SceneId.restaurant,
  'directions' => SceneId.station,
  'transport' => SceneId.street,
  'travel' => SceneId.airport,
  'neighbours' || 'family' || 'daily_life' || 'housing' => SceneId.home,
  'work' => SceneId.office,
  'emergencies' || 'health' => SceneId.clinic,
  'plans' || 'debates' || 'story' => SceneId.gathering,
  _ => SceneId.street,
};

/// The painted scene of [mission]: where its conversation happens. A blueprint whose place its situation does not
/// say (a ticket office is "travel", like an airport; help is asked for in the street, not at the clinic) names it.
SceneId sceneIdForMission(Mission mission) => switch (mission.blueprintKey) {
  'buy_train_ticket' => SceneId.station,
  'emergency_ask_help' => SceneId.street,
  'describe_your_day' => SceneId.office,
  'talk_about_hobbies' || 'join_a_club' => SceneId.park,
  'ask_for_advice' => SceneId.cafe,
  'post_a_parcel' => SceneId.office,
  'return_an_item' => SceneId.market,
  'lost_luggage' => SceneId.airport,
  _ => sceneIdForSituation(mission.situation),
};

/// Localized name of a painted scene (the badge in its corner).
String sceneTitle(AppLocalizations l10n, SceneId id) => switch (id) {
  SceneId.cafe => l10n.sceneCafe,
  SceneId.street => l10n.sceneStreet,
  SceneId.airport => l10n.sceneAirport,
  SceneId.market => l10n.sceneMarket,
  SceneId.home => l10n.sceneHome,
  SceneId.office => l10n.sceneOffice,
  SceneId.transit => l10n.sceneTransit,
  SceneId.restaurant => l10n.sceneRestaurant,
  SceneId.gathering => l10n.sceneGathering,
  SceneId.station => l10n.sceneStation,
  SceneId.park => l10n.scenePark,
  SceneId.clinic => l10n.sceneClinic,
};

String stopLabel(AppLocalizations l10n, PathStop stop) => switch (stop) {
  PathStop.learn => l10n.stopLearn,
  PathStop.practise => l10n.stopPractise,
  PathStop.play => l10n.stopPlay,
  PathStop.mission => l10n.stopMission,
  PathStop.talk => l10n.stopTalk,
};

/// An expression in the target language, written as the learner chose for the course ([ScriptDisplay]): its own script
/// (right-to-left when the script is) with the reading aid (Japanese kana) and the Latin romanization under it, the
/// Latin letters with the script under them, or either alone. A line without a romanization is written as it is.
class TargetText extends ConsumerWidget {
  final Expression expression;
  final CourseTrackInfo track;
  final double fontSize;
  final TextAlign textAlign;
  final Color? color;

  /// The colour of the line under the leading one, where the surface is not the page (a coloured bubble).
  final Color? underColor;

  const TargetText({super.key, required this.expression, required this.track, this.fontSize = 22, this.textAlign = TextAlign.start, this.color, this.underColor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    final align = textAlign == TextAlign.center ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final reading = expression.reading;
    final romanization = expression.romanization;
    final script = ref.watch(appStateProvider.select((s) => s.learner.scriptFor(track.id)));
    final latinLeads = romanization != null && script.latinLeads;
    final showsNative = romanization == null || script.showsNative;
    final showsLatin = romanization != null && script.showsLatin;
    final lead = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1.3,
      color: color ?? colors.textPrimary,
      fontFamilyFallback: fontFallbackFor(track),
    );
    final under = (fontSize * 0.68).clamp(12.0, double.infinity);

    Widget native({required bool leads}) => Semantics(
      localeForSubtree: contentLanguageOf(track),
      child: Text(
        expression.text,
        // Picks the font for characters that differ by language (Japanese kanji are not drawn with Chinese
        // forms on iOS and Android, whatever the interface language).
        locale: contentLocaleOf(track),
        textAlign: textAlign,
        textDirection: track.rtl ? TextDirection.rtl : TextDirection.ltr,
        style: leads ? lead : TextStyle(fontSize: under, height: 1.3, color: underColor ?? colors.textSecondary, fontFamilyFallback: fontFallbackFor(track)),
      ),
    );
    Widget latin({required bool leads}) => Text(
      romanization!,
      textAlign: textAlign,
      style: leads ? lead : TextStyle(fontSize: under, fontStyle: FontStyle.italic, color: underColor ?? colors.textMuted),
    );
    final readingAid = reading == null
        ? null
        : Semantics(
            localeForSubtree: contentLanguageOf(track),
            child: Text(
              reading,
              locale: contentLocaleOf(track),
              textAlign: textAlign,
              style: TextStyle(fontSize: fontSize * 0.6, color: underColor ?? colors.textSecondary, fontFamilyFallback: fontFallbackFor(track)),
            ),
          );
    const gap = SizedBox(height: 2);
    return Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: latinLeads
          ? [
              latin(leads: true),
              // The Latin letters already say how it sounds: no reading aid under the script.
              if (showsNative) ...[gap, native(leads: false)],
            ]
          : [
              native(leads: true),
              if (readingAid != null) ...[gap, readingAid],
              if (showsLatin) ...[gap, latin(leads: false)],
            ],
    );
  }
}

/// Word banks of a non-Latin course use Latin tokens (unless the learner reads its script alone and it has word tiles):
/// the matching sentence in the script is shown beside them while the learner reads the script.
class NativeTilePrompt extends ConsumerWidget {
  const NativeTilePrompt({super.key, required this.expression, required this.track, this.gap, this.wordCount});
  final Expression expression;
  final CourseTrackInfo track;
  final int? gap;
  final int? wordCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final script = ref.watch(appStateProvider.select((s) => s.scriptDisplay));
    // Shown beside Latin tiles only: a learner who reads the script alone builds from its own words.
    if (expression.romanization == null || !script.showsNative || tilesInOwnScript(track.primaryScript, script)) return const SizedBox.shrink();
    final words = expression.text.split(RegExp(r'\s+'));
    if (gap != null && words.length == wordCount && gap! < words.length) words[gap!] = '…';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        words.join(' '),
        locale: contentLocaleOf(track),
        textDirection: track.rtl ? TextDirection.rtl : TextDirection.ltr,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, fontFamilyFallback: fontFallbackFor(track)),
      ),
    );
  }
}

/// Top bar of every learn screen: close, the mission's name, and one rounded bar that fills up as the screen's work
/// is done — by step ([step] of [total]) or by [fraction] (0–1) for a long session — with the count at its end.
class LearnTopBar extends ConsumerWidget {
  final String title;
  final int step;
  final int total;

  /// The share of the screen's work done (else [step] of [total]).
  final double? fraction;
  final VoidCallback onClose;

  const LearnTopBar({super.key, required this.title, required this.step, required this.total, required this.onClose, this.fraction});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    final value = fraction ?? (total == 0 ? 0.0 : (step / total));
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 16, 6),
      child: Row(
        children: [
          IconButton(
            icon: Icon(LucideIcons.x, color: colors.textMuted, size: 24),
            tooltip: context.l10n.close,
            onPressed: onClose,
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.textMuted),
                ),
                const SizedBox(height: 6),
                Semantics(
                  label: context.l10n.stepOf(step, total),
                  child: ProgressPill(value: value, color: colors.successFill, height: 12),
                ),
              ],
            ),
          ),
          if (fraction == null && total > 0) ...[
            const SizedBox(width: 12),
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Text(
                  '$step/$total',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colors.textMuted),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Replay + slow buttons for one target-language line. Rendered only when the device has a voice for exactly
/// [locale] (null: the variety may not be voiced by a device synthesizer) — no disabled placeholder otherwise.
class ListenButtons extends ConsumerWidget {
  final String text;
  final String? locale;

  /// The line's bundle id: where the device has no voice for the course, the server's AI voice says it.
  final String? expressionId;
  final bool compact;

  /// Also offer the line slowly (off where there is only room for one button).
  final bool slow;

  const ListenButtons({super.key, required this.text, required this.locale, this.expressionId, this.compact = false, this.slow = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(lineVoiceProvider(locale)).asData?.value;
    if (voice == null || !voice.canSay(expressionId: expressionId)) return const SizedBox.shrink();
    voice.prepareRecording(expressionId);
    final l10n = context.l10n;
    // The server's voice is said to be an AI voice (screen readers hear it; the course page says so too).
    final ai = voice.aiFor(expressionId);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AudioChip(
          icon: ai ? LucideIcons.audioLines : LucideIcons.volume2,
          label: l10n.listen,
          semanticsLabel: ai ? l10n.listenAiVoiceSemantics : null,
          compact: compact,
          onTap: () => voice.say(text: text, expressionId: expressionId),
        ),
        if (slow) ...[
          const SizedBox(width: 8),
          AudioChip(
            icon: LucideIcons.turtle,
            label: l10n.listenSlowly,
            iconOnly: ref.watch(appStateProvider.select((s) => s.useLessonIcons)),
            semanticsLabel: ai ? l10n.listenSlowlyAiVoiceSemantics : l10n.listenSlowlySemantics,
            compact: compact,
            onTap: () => voice.say(text: text, expressionId: expressionId, slow: true),
          ),
        ],
      ],
    );
  }
}

/// Reads the exercise's context and question aloud again (the narrator, in the learner's instruction language).
/// Rendered only where something can read it.
class ReadAloudButton extends ConsumerWidget {
  final VoidCallback onPressed;

  /// Drawn tight beside a title (the default), or with the full room a finger needs.
  final bool compact;

  const ReadAloudButton({super.key, required this.onPressed, this.compact = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(narrationAvailableProvider).asData?.value != true) return const SizedBox.shrink();
    final colors = LangQuestColors.of(context);
    return IconButton(
      icon: Icon(LucideIcons.audioLines, size: 18, color: colors.textSecondary),
      tooltip: context.l10n.readAloud,
      visualDensity: compact ? VisualDensity.compact : null,
      onPressed: onPressed,
    );
  }
}

/// A rounded audio action — listen, record, play back — in the course accent, or in [background] / [foreground].
class AudioChip extends ConsumerWidget {
  final IconData icon;
  final String label;

  /// What a screen reader says, when it differs from [label] ("Slowly" → "Listen slowly").
  final String? semanticsLabel;

  /// Null disables the chip.
  final VoidCallback? onTap;
  final bool compact;
  final Color? background;
  final Color? foreground;

  final bool iconOnly;
  const AudioChip({
    this.iconOnly = false,
    super.key,
    required this.icon,
    required this.label,
    this.semanticsLabel,
    this.onTap,
    this.compact = false,
    this.background,
    this.foreground,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(appStateProvider.select((s) => s.accentFor(dark: Theme.of(context).brightness == Brightness.dark)));
    final ink = foreground ?? accent.primaryText;
    if (iconOnly) {
      return IconButton(
        tooltip: label,
        icon: Icon(icon, size: 20, semanticLabel: semanticsLabel),
        onPressed: onTap,
        style: IconButton.styleFrom(minimumSize: const Size.square(48), backgroundColor: background ?? accent.primarySoft, foregroundColor: ink),
      );
    }
    // Its own node: next to a phrase's meaning, the chip would otherwise merge with that text into one button.
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? 0.55 : 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 36 : 42),
            padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: compact ? 6 : 10),
            decoration: BoxDecoration(color: background ?? accent.primarySoft, borderRadius: BorderRadius.circular(14)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: ink),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The scene character: an initial in a ring that glows while they speak.
class CharacterBadge extends ConsumerWidget {
  final String name;
  final bool speaking;
  final double size;

  /// Show the name tag under the circle (off when the name is already written next to it).
  final bool showName;

  /// The character's face. Without one (a server character with no portrait yet) their initial stands in.
  final ClayLook? look;

  /// The badge stands for the learner (their turn to speak): a plain figure in the app's colour, never a face.
  final bool learner;

  /// The face breathes and sways when left alone. Off for a badge among many (a list): it still blinks and answers a
  /// touch.
  final bool idle;

  /// How the character takes the learner's reply (each new cue plays once).
  final ClayCue? cue;

  const CharacterBadge({
    super.key,
    required this.name,
    required this.speaking,
    this.size = 64,
    this.showName = true,
    this.look,
    this.learner = false,
    this.idle = true,
    this.cue,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(appStateProvider.select((s) => s.accentFor(dark: Theme.of(context).brightness == Brightness.dark)));
    final colors = LangQuestColors.of(context);
    final look = learner ? null : this.look;
    final edge = (speaking ? 4.0 : 3.0) * (size < 40 ? 0.7 : 1);
    final Widget inside;
    if (look != null) {
      inside = ClipOval(
        child: ClayFace(look: look, size: size - edge * 2, speaking: speaking, idle: idle, cue: cue),
      );
    } else if (learner) {
      inside = Icon(LucideIcons.user, size: size * 0.5, color: Colors.white);
    } else {
      inside = Text(
        name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase(),
        style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w800, color: const Color(0xFF7A3E00)),
      );
    }
    return Semantics(
      label: speaking ? context.l10n.speakingSemantics(name) : name,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: learner
                  ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8E7FF2), LangQuestColors.brandPrimary])
                  : const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE7C7), Color(0xFFFFC98A)]),
              border: Border.all(color: speaking ? accent.primary : Colors.white, width: edge),
              boxShadow: [
                if (speaking)
                  BoxShadow(color: accent.primary.withValues(alpha: 0.45), blurRadius: 16, spreadRadius: 2)
                else
                  BoxShadow(color: colors.shadow, blurRadius: 8, offset: const Offset(0, 2)),
              ],
            ),
            alignment: Alignment.center,
            child: inside,
          ).withMotion(
            context,
            // A gentle pulse while the character speaks.
            (a) => speaking ? a.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.05, duration: 520.ms, curve: Curves.easeInOut) : a,
          ),
          if (showName) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: LangQuestColors.brandInk.withValues(alpha: 0.78), borderRadius: BorderRadius.circular(8)),
              child: Text(
                name,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A line of the conversation as a chat bubble: the character's on the left, behind their initial; the learner's on
/// the right, in the course's colour. [faded]: a line already exchanged, kept above as the thread of the conversation.
class LineBubble extends ConsumerWidget {
  const LineBubble({
    super.key,
    required this.expression,
    required this.track,
    required this.meaning,
    required this.byLearner,
    this.speakerName = '',
    this.speakerLook,
    this.faded = false,
    this.speaking = false,
    this.fontSize = 18,
    this.footer,
  });

  final Expression expression;
  final CourseTrackInfo track;
  final String meaning;
  final bool byLearner;

  /// The character's name, written above their line.
  final String speakerName;

  /// The character's face, beside their line.
  final ClayLook? speakerLook;
  final bool faded;

  /// The character is saying this line now (their face glows, their mouth moves).
  final bool speaking;
  final double fontSize;

  /// Under the line: listening to it, recording it.
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = LangQuestColors.of(context);
    final accent = appState.accentFor(dark: Theme.of(context).brightness == Brightness.dark);
    const corner = Radius.circular(20);
    const tail = Radius.circular(6);
    final bubble = Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: byLearner ? accent.primarySoft : colors.surface,
        borderRadius: BorderRadiusDirectional.only(
          topStart: corner,
          topEnd: corner,
          bottomStart: byLearner ? corner : tail,
          bottomEnd: byLearner ? tail : corner,
        ),
        border: Border.all(color: byLearner ? accent.primary.withValues(alpha: 0.35) : colors.border),
        boxShadow: faded ? null : [BoxShadow(color: colors.shadow, blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!byLearner && speakerName.isNotEmpty) ...[
            Text(
              speakerName,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: accent.primaryText),
            ),
            const SizedBox(height: 3),
          ],
          TargetText(expression: expression, track: track, fontSize: fontSize),
          const SizedBox(height: 3),
          Text(meaning, style: TextStyle(fontSize: 13.5, height: 1.3, color: colors.textSecondary)),
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    );
    return Opacity(
      opacity: faded ? 0.62 : 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          mainAxisAlignment: byLearner ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (byLearner)
              const SizedBox(width: 44)
            else ...[
              CharacterBadge(name: speakerName, speaking: speaking, size: 36, showName: false, look: speakerLook, idle: false),
              const SizedBox(width: 8),
            ],
            Flexible(child: bubble),
            if (!byLearner) const SizedBox(width: 24),
          ],
        ),
      ),
    );
  }
}

/// The one primary action at the bottom of a learn screen: the tactile brand button.
class LearnPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Another fill than the brand purple (green to continue after a right answer).
  final Color? color;

  const LearnPrimaryButton({super.key, required this.label, required this.onPressed, this.icon, this.color});

  @override
  Widget build(BuildContext context) => TactileButton(label: label, onPressed: onPressed, icon: icon, color: color);
}

/// Shown instead of a learn screen when its mission is not in the active course (stale link, course switched).
class MissionUnavailable extends ConsumerWidget {
  const MissionUnavailable({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.mapPinOff, size: 40, color: colors.textMuted),
                const SizedBox(height: 12),
                Text(
                  context.l10n.missionNotFound,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: colors.textPrimary),
                ),
                const SizedBox(height: 20),
                LearnPrimaryButton(label: context.l10n.backHome, onPressed: () => context.go('/')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The scene's sound button, in a corner of the stage: turns the quiet sound of the place on or off. The choice is the
/// learner's setting (Settings › Sound of the place), so it holds for the next scenes too.
class PlaceSoundButton extends StatelessWidget {
  const PlaceSoundButton({super.key, required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The stage follows the theme: daylight in the light theme, evening in the dark one, as the scene's name does.
    final evening = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      toggled: on,
      label: l10n.placeSoundsSetting,
      onTap: () => onChanged(!on),
      excludeSemantics: true,
      child: Tooltip(
        message: on ? l10n.placeSoundsMute : l10n.placeSoundsUnmute,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!on),
          // A finger-sized target around a small round button.
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: evening ? const Color(0xCC19172A) : const Color(0xE6FFFFFF),
                  shape: BoxShape.circle,
                  boxShadow: evening ? null : const [BoxShadow(color: Color(0x1F1B1640), blurRadius: 8, offset: Offset(0, 2))],
                ),
                child: Icon(on ? LucideIcons.volume2 : LucideIcons.volumeX, size: 15, color: evening ? Colors.white : const Color(0xFF2E2A4A)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The foot of a conversation: the microphone and the way on, always in the same place while the lines above scroll.
/// It scrolls itself only when the text is very large.
class ConversationDock extends ConsumerWidget {
  const ConversationDock({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 10, bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: 10), child],
            ],
          ),
        ),
      ),
    );
  }
}
