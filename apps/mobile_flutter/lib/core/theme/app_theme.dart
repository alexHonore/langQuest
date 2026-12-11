import 'package:flutter/material.dart';

import '../layout/motion.dart';
import 'accents.dart';
import 'colors.dart';
import 'script_fonts.dart';
import 'typography.dart';

/// Corner radii of the design system: small controls, cards, sheets.
abstract final class Radii {
  static const double control = 16;
  static const double card = 22;
  static const double sheet = 28;
  static const double pill = 999;
}

/// The Material theme: brand purple for every action and selection, white cards on a soft canvas (light) or ink
/// surfaces (dark), rounded, generous controls. Stock buttons, chips, switches, sheets and dialogs are styled here so a
/// screen that uses them matches the custom components (TactileButton, SurfaceCard) without styling of its own.
ThemeData buildAppTheme(LangQuestColors colors, CourseAccent accent, {required bool isDark}) {
  final brightness = isDark ? Brightness.dark : Brightness.light;
  final textTheme = LangQuestTypography.createTextTheme(colors);
  final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control));
  const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.1);
  final theme = ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: colors.background,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: accent.primary,
      onPrimary: accent.onPrimary,
      // Selected SegmentedButton segment and ChoiceChip: a soft purple with purple text.
      secondary: accent.primarySoft,
      onSecondary: accent.primaryText,
      secondaryContainer: accent.primarySoft,
      onSecondaryContainer: accent.primaryText,
      tertiary: colors.amber,
      onTertiary: colors.onAmber,
      error: colors.error,
      onError: colors.surface,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      surfaceContainerLowest: colors.surface,
      surfaceContainerLow: colors.surface,
      surfaceContainer: colors.elevated,
      surfaceContainerHigh: colors.elevated,
      surfaceContainerHighest: colors.surfaceMuted,
      outline: colors.borderStrong,
      outlineVariant: colors.border,
      shadow: colors.shadow,
    ),
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: colors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: displayStyle(size: 21, color: colors.textPrimary),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent.primary,
        foregroundColor: accent.onPrimary,
        disabledBackgroundColor: colors.surfaceMuted,
        disabledForegroundColor: colors.textMuted,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: controlShape,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accent.primary,
        foregroundColor: accent.onPrimary,
        minimumSize: const Size(64, 52),
        shape: controlShape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.textPrimary,
        backgroundColor: colors.surface,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: BorderSide(color: colors.border, width: 1.5),
        shape: controlShape,
        textStyle: buttonText.copyWith(fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent.primaryText,
        minimumSize: const Size(48, 44),
        shape: controlShape,
        textStyle: buttonText.copyWith(fontSize: 15),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: colors.textSecondary, minimumSize: const Size(44, 44)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: colors.surface,
        foregroundColor: colors.textSecondary,
        selectedBackgroundColor: accent.primarySoft,
        selectedForegroundColor: accent.primaryText,
        side: BorderSide(color: colors.border, width: 1.5),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        shape: controlShape,
        minimumSize: const Size(48, 44),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.surface,
      selectedColor: accent.primarySoft,
      checkmarkColor: accent.primaryText,
      labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: colors.textPrimary),
      secondaryLabelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: accent.primaryText),
      side: BorderSide(color: colors.border, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.pill)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    cardTheme: CardThemeData(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: BorderSide(color: colors.border),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: colors.textSecondary,
      titleTextStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: colors.textPrimary),
      subtitleTextStyle: TextStyle(fontSize: 13.5, height: 1.35, color: colors.textSecondary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
    ),
    dividerTheme: DividerThemeData(color: colors.border, thickness: 1, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : colors.borderStrong),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accent.primary : colors.surfaceMuted),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accent.primary : colors.borderStrong),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accent.primary : Colors.transparent),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      side: BorderSide(color: colors.borderStrong, width: 1.5),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accent.primary : colors.borderStrong)),
    sliderTheme: SliderThemeData(activeTrackColor: accent.primary, thumbColor: accent.primary, inactiveTrackColor: colors.surfaceMuted),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent.primary, linearTrackColor: colors.surfaceMuted, circularTrackColor: colors.surfaceMuted),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surface,
      hintStyle: TextStyle(color: colors.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: colors.border, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: colors.border, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: accent.primary, width: 2),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card)),
      titleTextStyle: displayStyle(size: 20, color: colors.textPrimary),
      contentTextStyle: TextStyle(fontSize: 15, height: 1.45, color: colors.textSecondary),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: colors.textPrimary, borderRadius: BorderRadius.circular(10)),
      textStyle: TextStyle(color: colors.background, fontSize: 13),
    ),
    // The platform's page transitions, standing still under reduced motion.
    pageTransitionsTheme: MotionAwarePageTransitions.theme(),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.textPrimary,
      contentTextStyle: TextStyle(color: colors.background, fontSize: 14.5, fontWeight: FontWeight.w500),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control)),
    ),
  );
  // Every text style, including the Material defaults this theme does not set, falls back to the bundled script fonts.
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamilyFallback: scriptFontFallback),
    primaryTextTheme: theme.primaryTextTheme.apply(fontFamilyFallback: scriptFontFallback),
  );
}
