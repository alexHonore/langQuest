import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import 'accent_catalog.dart';

extension ActiveLab on AppState {
  LabAccent? get lab {
    final course = activeCourse;
    return course == null ? null : selectedAccent(course.track.id, course.source, learner.activeEnrollment?.labAccent);
  }
}

/// Selection is a draft while enrolling. Leaving the detail screen or
/// changing the source never writes a preference for the wrong course.
class AccentChoice extends ConsumerWidget {
  const AccentChoice({super.key, required this.options, required this.selected, required this.onChanged, this.onboarding = false});

  final List<LabAccent> options;
  final LabAccent selected;
  final ValueChanged<LabAccent> onChanged;
  final bool onboarding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = LangQuestColors.of(context);
    final l = context.l10n;
    final ui = ref.watch(appStateProvider.select((s) => s.uiLanguage));
    final deviceVoice = !selected.courseAudio && ref.watch(voiceAvailableProvider(selected.locale)).asData?.value == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onboarding) ...[Text(l.labTitle, style: eyebrowStyle(c.accentText)), const SizedBox(height: 5)],
        Semantics(
          header: true,
          child: Text(l.labChoose, style: displayStyle(size: 19, color: c.textPrimary)),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final option in options)
              ChoiceChip(
                key: ValueKey('accent-${option.locale}'),
                label: Text(option.name(ui)),
                selected: option == selected,
                onSelected: (_) => onChanged(option),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          [if (onboarding) l.labOptional, if (!selected.courseAudio) deviceVoice ? l.labDevice : l.labGuide].join(' '),
          style: TextStyle(fontSize: 13, color: c.textSecondary, height: 1.35),
        ),
      ],
    );
  }
}

class LabEntry extends StatelessWidget {
  const LabEntry({super.key, this.challenge = false});
  final bool challenge;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final colors = LangQuestColors.of(context);
    return ActionRow(
      icon: challenge ? LucideIcons.gamepad2 : LucideIcons.audioLines,
      tint: challenge ? colors.cyanText : colors.accentText,
      title: challenge ? l.labChallenge : l.labTitle,
      subtitle: challenge ? l.labGamePitch : l.labPitch,
      onTap: () => context.push(challenge ? '/play/accents' : '/accent-lab'),
    );
  }
}
