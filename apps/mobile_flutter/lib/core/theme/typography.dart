import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colors.dart';
import 'script_fonts.dart';

/// The display face (Outfit) for titles and numbers: the bundled weights only (semi-bold, bold), with the script
/// fonts behind it for names in other scripts.
TextStyle displayStyle({required double size, required Color color, bool bold = true, double height = 1.15, double letterSpacing = -0.2}) => GoogleFonts.outfit(
  fontSize: size,
  fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
).copyWith(fontFamilyFallback: scriptFontFallback);

/// A small upper-case label above a title ("CHAPTER 1 · MISSION 2", "YOUR TURN").
TextStyle eyebrowStyle(Color color, {double size = 12}) =>
    TextStyle(fontSize: size, fontWeight: FontWeight.w700, letterSpacing: 0.8, height: 1.2, color: color);

/// The interface's type scale: Outfit for headings, Inter for reading. Sizes follow the design system (interface
/// 15–17 px, titles 20–30 px); target-language phrases are set larger by [TargetText] itself.
class LangQuestTypography {
  /// Load exactly the faces used by the theme during the catalog fetch so
  /// the first lesson frame already has its final text metrics.
  static Future<void> preload() async {
    await GoogleFonts.pendingFonts([createTextTheme(LangQuestColors.light)]);
  }

  static TextTheme createTextTheme(LangQuestColors colors) {
    return TextTheme(
      displayLarge: GoogleFonts.outfit(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -0.6, height: 1.1, color: colors.textPrimary),
      displayMedium: GoogleFonts.outfit(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.15, color: colors.textPrimary),
      displaySmall: GoogleFonts.outfit(fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -0.2, height: 1.2, color: colors.textPrimary),
      headlineMedium: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w700, height: 1.2, color: colors.textPrimary),
      headlineSmall: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w600, height: 1.25, color: colors.textPrimary),
      titleLarge: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3, color: colors.textPrimary),
      titleMedium: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, height: 1.3, color: colors.textPrimary),
      titleSmall: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, height: 1.3, color: colors.textPrimary),
      bodyLarge: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w400, height: 1.45, color: colors.textPrimary),
      bodyMedium: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w400, height: 1.4, color: colors.textSecondary),
      bodySmall: GoogleFonts.inter(fontSize: 12.5, fontWeight: FontWeight.w400, height: 1.35, color: colors.textMuted),
      labelLarge: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.1, color: colors.textPrimary),
      labelMedium: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: colors.textSecondary),
      labelSmall: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: 0.2, color: colors.textMuted),
    );
  }
}
