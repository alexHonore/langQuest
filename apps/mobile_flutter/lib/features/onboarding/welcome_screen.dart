import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/layout/spaced_page.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_widgets.dart';
import '../account/display_settings.dart';
import '../adventure/story_widgets.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';

/// First run: what LangQuest is, and the interface language (English or French).
///
/// Adventure learners get the simplified layout ([_StoryWelcome]): the language as a small switch, Melo, one line and
/// the one purple button. The form they speak about themselves in is asked with their first name (ArrivalScreen).
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    if (appState.learner.adventure) return const _StoryWelcome();
    final colors = appState.colors;
    final l10n = context.l10n;
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3 || (appState.learner.adventure && MediaQuery.sizeOf(context).width < 360);
    final adventure = appState.learner.adventure;
    final height = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical;
    final compact = adventure && height < 705;
    final mascot = adventure ? (height * (compact ? .18 : .22)).clamp(80.0, 190.0) : 196.0;
    final language = SegmentedButton<String>(
      segments: [for (final code in supportedInstructionLanguages) ButtonSegment(value: code, label: Text(code == 'en' ? 'English' : 'Français'))],
      selected: {appState.uiLanguage},
      showSelectedIcon: false,
      onSelectionChanged: (s) => ref.read(appStateProvider.notifier).setUiLanguage(s.first),
    );
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            // The interface language first, where a reader who landed in the wrong one looks for it. At large text
            // sizes the two names need the whole row.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  if (!largeText) ...[
                    const Spacer(),
                    Icon(LucideIcons.globe, size: 18, color: colors.textSecondary, semanticLabel: l10n.welcomeLanguageLabel),
                    const SizedBox(width: 8),
                  ],
                  largeText ? Expanded(child: language) : language,
                ],
              ),
            ),
            Expanded(
              child: SpacedPage(
                padding: compact ? const EdgeInsets.fromLTRB(14, 4, 14, 8) : const EdgeInsets.fromLTRB(24, 16, 24, 16),
                top: [
                  Center(
                    child: Container(
                      width: mascot,
                      height: mascot,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: appState.accent.primarySoft, shape: BoxShape.circle),
                      child: MeloWidget(state: MeloState.welcome, size: adventure ? mascot * .84 : 164),
                    ),
                  ),
                  SizedBox(height: compact ? 10 : 24),
                  Semantics(
                    header: true,
                    child: Text(
                      appState.learner.adventure ? l10n.journeyWelcome : l10n.welcomeTitle,
                      textAlign: TextAlign.center,
                      style: displayStyle(size: compact ? 23 : 30, color: colors.textPrimary),
                    ),
                  ),
                  if (!compact || height >= 610) ...[
                    SizedBox(height: compact ? 7 : 12),
                    Text(
                      adventure ? l10n.journeyWelcomeBody : l10n.welcomeBody,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: compact ? 14 : 15.5, height: compact ? 1.25 : 1.45, color: colors.textSecondary),
                    ),
                  ],
                ],
                bottom: [
                  SurfaceCard(padding: compact ? const EdgeInsets.all(10) : const EdgeInsets.fromLTRB(14, 14, 14, 12), child: const SpeakerFormPicker()),
                  const SizedBox(height: 16),
                  LearnPrimaryButton(label: l10n.welcomeContinue, icon: LucideIcons.chevronRight, onPressed: () => context.push('/welcome/courses')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The first screen for an Adventure learner, in the simplified layout: Melo, what LangQuest is in one line, and the
/// one purple button. The interface language is a switch of two letters in the corner.
class _StoryWelcome extends ConsumerWidget {
  const _StoryWelcome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mascot = ref.watch(appStateProvider.select((s) => s.learner.mascot));
    final l10n = context.l10n;
    final height = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical;
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final small = height < 640;
    // Melo takes the room the screen can give: 250 across on a tall phone, less on a short one or at large text.
    final disc = (height * (largeText ? .2 : .3)).clamp(104.0, 250.0);
    return Scaffold(
      backgroundColor: paperOf(context),
      body: SafeArea(
        child: Column(
          children: [
            // The interface language first, where a reader who landed in the wrong one looks for it.
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(alignment: AlignmentDirectional.centerEnd, child: _LanguageSwitch()),
            ),
            Expanded(
              child: SpacedPage(
                padding: EdgeInsets.fromLTRB(20, 8, 20, small ? 16 : 24),
                top: [
                  if (mascot) ...[
                    Center(
                      child: Container(
                        width: disc,
                        height: disc,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: lilacOf(context), shape: BoxShape.circle),
                        child: MeloWidget(state: MeloState.welcome, size: disc * .856),
                      ),
                    ),
                    SizedBox(height: small ? 18 : 30),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.welcomeTitle,
                        textAlign: TextAlign.center,
                        style: displayStyle(size: small ? 26 : 31, color: inkOf(context), letterSpacing: -.7, height: 1.12),
                      ),
                    ),
                  ),
                  SizedBox(height: small ? 8 : 12),
                  // One line where the phone allows it (a little smaller on the narrowest).
                  Text(
                    l10n.welcomeShort,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: small ? 15 : 16, height: 1.4, color: mutedOf(context)),
                  ),
                ],
                bottom: [
                  LearnPrimaryButton(label: l10n.welcomeContinue, icon: LucideIcons.arrowRight, color: storyPurple, onPressed: () => context.push('/welcome/courses')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The interface language as a switch: two letters for each, its whole name read out.
class _LanguageSwitch extends ConsumerWidget {
  const _LanguageSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appStateProvider.select((s) => s.uiLanguage));
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: context.l10n.welcomeLanguageLabel,
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: nightOf(context) ? colors.border : const Color(0xffeeecf7), borderRadius: BorderRadius.circular(26)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final code in supportedInstructionLanguages)
              Semantics(
                container: true,
                button: true,
                selected: code == current,
                label: code == 'en' ? 'English' : 'Français',
                excludeSemantics: true,
                child: Material(
                  color: code == current ? colors.surface : Colors.transparent,
                  elevation: code == current ? 1 : 0,
                  shadowColor: const Color(0x662a2160),
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('language-$code'),
                    onTap: () => ref.read(appStateProvider.notifier).setUiLanguage(code),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Text(
                            code.toUpperCase(),
                            style: TextStyle(fontSize: 14, fontWeight: code == current ? FontWeight.w700 : FontWeight.w600, color: code == current ? inkOf(context) : mutedOf(context)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
