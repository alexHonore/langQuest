import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/backend/account.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/spaced_page.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_widgets.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';

/// While LangQuest is in testing, a build with a server opens on a passcode (`POST /v1/tester/unlock`) instead of a
/// sign-in: nothing of the app is built until this device is signed in, to its own tester account (or an account it
/// already had). A build without a server (offline, CI) has no passcode to check and opens as it always did.
class PasscodeGate extends ConsumerWidget {
  const PasscodeGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(backendConfigProvider) == null) return child;
    if (ref.watch(accountProvider.select((a) => a.user != null))) return child;
    // Above the router's navigator, so the text field gets an overlay of its own.
    return Overlay(initialEntries: [OverlayEntry(builder: (_) => const PasscodeScreen())]);
  }
}

class PasscodeScreen extends ConsumerStatefulWidget {
  const PasscodeScreen({super.key});

  @override
  ConsumerState<PasscodeScreen> createState() => _PasscodeScreenState();
}

class _PasscodeScreenState extends ConsumerState<PasscodeScreen> {
  final _passcode = TextEditingController();
  final _focus = FocusNode();
  bool _shown = false;
  PasscodeOutcome? _outcome;
  bool _empty = false;

  @override
  void dispose() {
    _passcode.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _passcode.text.trim();
    if (code.isEmpty) {
      setState(() => _empty = true);
      return;
    }
    setState(() => _empty = false);
    final outcome = await ref.read(accountProvider.notifier).unlockWithPasscode(code);
    if (!mounted) return;
    setState(() => _outcome = outcome);
    if (outcome is PasscodeWrong) {
      _passcode.clear();
      _focus.requestFocus();
    }
  }

  String _when(BuildContext context, DateTime at) {
    final local = MaterialLocalizations.of(context);
    final time = local.formatTimeOfDay(TimeOfDay.fromDateTime(at), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
    final now = DateTime.now();
    final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
    return sameDay ? time : '${local.formatMediumDate(at)}, $time';
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final busy = ref.watch(accountProvider.select((a) => a.busy));
    final locked = _outcome is PasscodeLocked;
    final message = _empty
        ? l10n.passcodeEmpty
        : switch (_outcome) {
            PasscodeWrong(:final attemptsLeft) => l10n.passcodeWrong(attemptsLeft),
            PasscodeLocked(:final retryAt) => l10n.passcodeLocked(_when(context, retryAt)),
            PasscodeUnavailable(:final closed) => closed ? l10n.passcodeClosed : l10n.passcodeUnreachable,
            _ => null,
          };
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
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
                top: [
                  Center(
                    child: Container(
                      width: 156,
                      height: 156,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: accent.primarySoft, shape: BoxShape.circle),
                      child: const MeloWidget(state: MeloState.welcome, size: 128),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.passcodeTitle,
                      textAlign: TextAlign.center,
                      style: displayStyle(size: 28, color: colors.textPrimary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.passcodeBody,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, height: 1.45, color: colors.textSecondary),
                  ),
                ],
                bottom: [
                  AutofillGroup(
                    child: TextField(
                      controller: _passcode,
                      focusNode: _focus,
                      obscureText: !_shown,
                      enabled: !locked,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.go,
                      onSubmitted: (_) => busy || locked ? null : _submit(),
                      style: TextStyle(fontSize: 17, color: colors.textPrimary),
                      decoration: InputDecoration(
                        labelText: l10n.passcodeField,
                        prefixIcon: Icon(LucideIcons.keyRound, size: 18, color: colors.textMuted),
                        suffixIcon: IconButton(
                          tooltip: _shown ? l10n.passcodeHide : l10n.passcodeShow,
                          icon: Icon(_shown ? LucideIcons.eyeOff : LucideIcons.eye, size: 18, color: colors.textMuted),
                          onPressed: () => setState(() => _shown = !_shown),
                        ),
                        filled: true,
                        fillColor: colors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: colors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: colors.border),
                        ),
                      ),
                    ),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 10),
                    // Announced when it appears.
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, height: 1.4, color: _outcome is PasscodeUnavailable ? colors.textSecondary : colors.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (busy)
                    const SizedBox(height: 54, child: Center(child: CircularProgressIndicator()))
                  else
                    LearnPrimaryButton(label: l10n.passcodeOpen, icon: LucideIcons.chevronRight, onPressed: locked ? null : _submit),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
