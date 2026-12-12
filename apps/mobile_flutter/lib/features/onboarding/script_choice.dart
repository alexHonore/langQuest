import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_bundle.dart';
import '../../core/content/content_models.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/script_fonts.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_widgets.dart';

/// Whether the learner chooses how [track] is written: its script is not Latin.
bool hasScriptChoice(CourseTrackInfo track) => track.usesRomanization;

/// A line of [trackId]'s first mission that has Latin letters, to show the choices on: a greeting when there is one.
Expression? scriptSampleOf(ContentBundle content, String trackId) {
  final chapters = content.chapters.where((c) => c.courseTrackId == trackId);
  final first = chapters.isEmpty || chapters.first.missions.isEmpty ? null : chapters.first.missions.first;
  if (first == null) return null;
  final written = [
    for (final e in first.expressions)
      if (e.romanization != null) e,
  ];
  return written.where((e) => e.intentKey.contains('greet')).firstOrNull ?? written.firstOrNull;
}

/// The name of each choice, for [script] (an ISO 15924 code such as `Cyrl`).
String scriptChoiceLabel(AppLocalizations l10n, ScriptDisplay display, String script) => switch (display) {
  ScriptDisplay.nativeOnly => l10n.scriptOwn(script),
  ScriptDisplay.nativeFirst => l10n.scriptOwnFirst(script),
  ScriptDisplay.latinFirst => l10n.scriptLatinFirst,
  ScriptDisplay.latinOnly => l10n.scriptLatin,
};

/// How [track] (a course whose script is not Latin) is written for the learner ([ScriptDisplay]): its own script, both
/// with one first, or Latin letters, each choice shown on [sample]. Saved as soon as it is chosen.
class ScriptChoice extends ConsumerWidget {
  const ScriptChoice({super.key, required this.track, required this.sample});

  final CourseTrackInfo track;

  /// One of the course's lines, written as each choice would write it (none: the choices are named only).
  final Expression? sample;

  /// The order they are offered in: the script alone, the two mixes, Latin letters alone.
  static const order = [ScriptDisplay.nativeOnly, ScriptDisplay.nativeFirst, ScriptDisplay.latinFirst, ScriptDisplay.latinOnly];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = LangQuestColors.of(context);
    final accent = ref.watch(appStateProvider.select((s) => s.accentFor(dark: Theme.of(context).brightness == Brightness.dark)));
    final l10n = context.l10n;
    final chosen = ref.watch(appStateProvider.select((s) => s.learner.scriptFor(track.id)));
    final sample = this.sample;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final display
            in ref.watch(appStateProvider.select((s) => s.learner.adventure))
                ? const [ScriptDisplay.latinFirst, ScriptDisplay.latinOnly, ScriptDisplay.nativeFirst, ScriptDisplay.nativeOnly]
                : order)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Option(
              label: scriptChoiceLabel(l10n, display, track.primaryScript),
              selected: display == chosen,
              accent: accent.primary,
              soft: accent.primarySoft,
              onTap: () => ref.read(appStateProvider.notifier).setScriptDisplay(track.id, display),
              preview: sample == null ? null : _Preview(track: track, written: writtenAs(display, sample.text, sample.romanization), colors: colors),
            ),
          ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.label, required this.selected, required this.accent, required this.soft, required this.onTap, required this.preview});

  final String label;
  final bool selected;
  final Color accent;
  final Color soft;
  final VoidCallback onTap;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    // One node per choice: its name, whether it is the one chosen, and the tap.
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        button: true,
        child: Material(
          color: selected ? soft : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: selected ? accent : colors.border, width: selected ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  children: [
                    Icon(selected ? LucideIcons.circleCheck : LucideIcons.circle, size: 22, color: selected ? accent : colors.textMuted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            label,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: colors.textPrimary),
                          ),
                          if (preview != null) ...[const SizedBox(height: 4), ExcludeSemantics(child: preview!)],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A line written one way: what leads, then what is under it, smaller.
class _Preview extends StatelessWidget {
  const _Preview({required this.track, required this.written, required this.colors});

  final CourseTrackInfo track;
  final ({String lead, String? under, bool latinLeads}) written;
  final LangQuestColors colors;

  @override
  Widget build(BuildContext context) {
    final fonts = fontFallbackFor(track);
    final locale = contentLocaleOf(track);
    final native = TextStyle(fontSize: 18, fontWeight: FontWeight.w600, height: 1.3, color: colors.textPrimary, fontFamilyFallback: fonts);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(written.lead, locale: written.latinLeads ? null : locale, textDirection: !written.latinLeads && track.rtl ? TextDirection.rtl : TextDirection.ltr, style: native),
        if (written.under case final under?)
          Text(
            under,
            locale: written.latinLeads ? locale : null,
            textDirection: written.latinLeads && track.rtl ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(fontSize: 13.5, height: 1.3, fontStyle: written.latinLeads ? FontStyle.normal : FontStyle.italic, color: colors.textMuted, fontFamilyFallback: fonts),
          ),
      ],
    );
  }
}
