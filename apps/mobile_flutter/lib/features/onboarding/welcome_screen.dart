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
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';

/// First run: what LangQuest is, and the interface language (English or French).
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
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
