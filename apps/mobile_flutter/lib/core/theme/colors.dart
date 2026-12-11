import 'package:flutter/material.dart';

/// LangQuest semantic color tokens: one brand purple for every action, warm lantern orange, success green,
/// correction coral and listening blue, on a soft canvas (light, the default) or deep ink (dark, and always for calls).
///
/// Text tokens (`textPrimary/Secondary/Muted`, `accentText`, `success`, `error`, `amberText`, `cyanText`) reach WCAG AA
/// (4.5:1) on `surface`, `elevated` and `background`; the `*Fill` tokens are for graphics (progress, nodes, borders)
/// and reach 3:1. Course hues are not part of this: they tint artwork only ([CourseAccent.lantern]).
class LangQuestColors {
  /// The palette of where [context] sits: the app's look, or the dark one inside a call (which overrides the theme).
  static LangQuestColors of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color background;
  final Color surface;
  final Color elevated;
  final Color surfaceMuted;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color onAccent;
  final Color accent;
  final Color accentStrong;
  final Color accentSoft;
  final Color accentText;
  final Color amber;
  final Color amberText;
  final Color onAmber;
  final Color cyan;
  final Color cyanText;
  final Color onCyan;
  final Color success;

  /// Bright green for graphics: progress fills, completed nodes, a right answer's border.
  final Color successFill;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color error;

  /// Coral for graphics: a wrong answer's border, a correction's marker.
  final Color errorFill;
  final Color errorSoft;
  final Color info;
  final Color infoSoft;
  final Color border;
  final Color borderStrong;
  final Color focusRing;
  final Color overlay;

  /// The soft shadow under cards and tactile buttons.
  final Color shadow;
  final Color sceneScrim;
  final Color onScrim;
  final Color celebrationA;
  final Color celebrationB;
  final Color celebrationC;
  final List<Color> lantern;
  final GlassColors glass;
  final SpeechStateColors speech;

  const LangQuestColors({
    required this.background,
    required this.surface,
    required this.elevated,
    required this.surfaceMuted,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.onAccent,
    required this.accent,
    required this.accentStrong,
    required this.accentSoft,
    required this.accentText,
    required this.amber,
    required this.amberText,
    required this.onAmber,
    required this.cyan,
    required this.cyanText,
    required this.onCyan,
    required this.success,
    required this.successFill,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.error,
    required this.errorFill,
    required this.errorSoft,
    required this.info,
    required this.infoSoft,
    required this.border,
    required this.borderStrong,
    required this.focusRing,
    required this.overlay,
    required this.shadow,
    required this.sceneScrim,
    required this.onScrim,
    required this.celebrationA,
    required this.celebrationB,
    required this.celebrationC,
    required this.lantern,
    required this.glass,
    required this.speech,
  });

  /// Brand constants (the assessment's palette).
  static const brandPrimary = Color(0xFF6654E8);
  static const brandPrimaryEdge = Color(0xFF4A39C4);
  static const brandLantern = Color(0xFFFFAC45);
  static const brandSuccess = Color(0xFF35C98A);
  static const brandCorrection = Color(0xFFF17474);
  static const brandListening = Color(0xFF44BBD4);
  static const brandInk = Color(0xFF19172A);
  static const brandCanvas = Color(0xFFF6F5FB);

  static const LangQuestColors light = LangQuestColors(
    background: brandCanvas,
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEEECF7),
    textPrimary: brandInk,
    textSecondary: Color(0xFF4E4A66),
    textMuted: Color(0xFF666280),
    onAccent: Color(0xFFFFFFFF),
    accent: brandPrimary,
    accentStrong: Color(0xFF5443D9),
    accentSoft: Color(0xFFEEEBFF),
    accentText: Color(0xFF5443D9),
    amber: brandLantern,
    amberText: Color(0xFF9A5A00),
    onAmber: Color(0xFF2B1A00),
    cyan: brandListening,
    cyanText: Color(0xFF106F84),
    onCyan: Color(0xFF052A33),
    success: Color(0xFF157A52),
    successFill: Color(0xFF22A86F),
    successSoft: Color(0xFFE4F6EC),
    warning: Color(0xFF9A5A00),
    warningSoft: Color(0xFFFFF3E0),
    error: Color(0xFFC23B48),
    errorFill: Color(0xFFE25A5A),
    errorSoft: Color(0xFFFDECEC),
    info: Color(0xFF106F84),
    infoSoft: Color(0xFFE3F5F9),
    border: Color(0xFFE4E1F0),
    borderStrong: Color(0xFF8E89A8),
    focusRing: brandPrimary,
    overlay: Color(0x991A1430),
    shadow: Color(0x1A2A2160),
    sceneScrim: Color(0x731A1430),
    onScrim: Color(0xFFFFFFFF),
    celebrationA: brandPrimary,
    celebrationB: brandLantern,
    celebrationC: brandSuccess,
    lantern: [brandPrimary, brandListening, brandLantern],
    glass: GlassColors(
      fill: Color(0xFFFFFFFF),
      fillStrong: Color(0xFFFFFFFF),
      border: Color(0xFFE4E1F0),
      borderStrong: Color(0xFFD8D4E8),
      solid: Color(0xFFFFFFFF),
      solidStrong: Color(0xFFFFFFFF),
    ),
    speech: SpeechStateColors(
      listening: Color(0xFF106F84),
      speaking: Color(0xFF5443D9),
      thinking: Color(0xFF666280),
      reconnecting: Color(0xFF9A5A00),
      error: Color(0xFFC23B48),
    ),
  );

  static const LangQuestColors dark = LangQuestColors(
    background: Color(0xFF17152B),
    surface: Color(0xFF221F37),
    elevated: Color(0xFF2A2742),
    surfaceMuted: Color(0xFF34304E),
    textPrimary: Color(0xFFF4F2FF),
    textSecondary: Color(0xFFC4C0DA),
    textMuted: Color(0xFFA09BBA),
    onAccent: Color(0xFFFFFFFF),
    accent: brandPrimary,
    accentStrong: Color(0xFF7B6BF0),
    accentSoft: Color(0xFF2D2858),
    accentText: Color(0xFFA99DFF),
    amber: brandLantern,
    amberText: Color(0xFFFFC277),
    onAmber: Color(0xFF2B1A00),
    cyan: brandListening,
    cyanText: Color(0xFF6FD0E4),
    onCyan: Color(0xFF062A33),
    success: Color(0xFF4FD69B),
    successFill: Color(0xFF2BB97A),
    successSoft: Color(0xFF173A2E),
    warning: Color(0xFFFFC277),
    warningSoft: Color(0xFF3A2C14),
    error: Color(0xFFFF8F8F),
    errorFill: Color(0xFFF17474),
    errorSoft: Color(0xFF43202A),
    info: Color(0xFF6FD0E4),
    infoSoft: Color(0xFF123540),
    border: Color(0xFF37334F),
    borderStrong: Color(0xFF77729A),
    focusRing: Color(0xFFA99DFF),
    overlay: Color(0xB8100E20),
    shadow: Color(0x66000000),
    sceneScrim: Color(0x8C100E20),
    onScrim: Color(0xFFFFFFFF),
    celebrationA: Color(0xFF8B7CF0),
    celebrationB: brandLantern,
    celebrationC: brandSuccess,
    lantern: [Color(0xFF8B7CF0), brandListening, brandLantern],
    glass: GlassColors(
      fill: Color(0x14FFFFFF),
      fillStrong: Color(0x1FFFFFFF),
      border: Color(0x24FFFFFF),
      borderStrong: Color(0x33FFFFFF),
      solid: Color(0xFF221F37),
      solidStrong: Color(0xFF2A2742),
    ),
    speech: SpeechStateColors(
      listening: Color(0xFF6FD0E4),
      speaking: Color(0xFFA99DFF),
      thinking: Color(0xFFC4C0DA),
      reconnecting: Color(0xFFFFC277),
      error: Color(0xFFFF8F8F),
    ),
  );
}

class GlassColors {
  final Color fill;
  final Color fillStrong;
  final Color border;
  final Color borderStrong;
  final Color solid;
  final Color solidStrong;

  const GlassColors({
    required this.fill,
    required this.fillStrong,
    required this.border,
    required this.borderStrong,
    required this.solid,
    required this.solidStrong,
  });
}

class SpeechStateColors {
  final Color listening;
  final Color speaking;
  final Color thinking;
  final Color reconnecting;
  final Color error;

  const SpeechStateColors({required this.listening, required this.speaking, required this.thinking, required this.reconnecting, required this.error});
}
