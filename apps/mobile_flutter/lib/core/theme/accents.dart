import 'package:flutter/material.dart';

import '../content/content_models.dart';
import 'colors.dart';

/// The active course's accent: the brand's action colours plus three artwork hues derived from the course cover recipe
/// (`@langquest/ui` COVER_RECIPES, carried by the content bundle).
class CourseAccent {
  final String? trackId;
  final List<double> hues;
  final List<Color> lantern;
  final Color primary;
  final Color primaryStrong;
  final Color primarySoft;
  final Color onPrimary;
  final Color primaryText;
  final Color ring;
  final bool tinted;

  const CourseAccent({
    this.trackId,
    required this.hues,
    required this.lantern,
    required this.primary,
    required this.primaryStrong,
    required this.primarySoft,
    required this.onPrimary,
    required this.primaryText,
    required this.ring,
    required this.tinted,
  });

  static Color hslToColor(double h, double s, double l, [double a = 1.0]) {
    return HSLColor.fromAHSL(a, (h % 360), s.clamp(0.0, 1.0), l.clamp(0.0, 1.0)).toColor();
  }

  /// WCAG contrast ratio between two opaque colors.
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  static const _ink = Color(0xFF19172A);

  /// White or LangQuest ink, whichever reads better on [background] (labels on course-coloured buttons).
  static Color readableOn(Color background) => contrast(Colors.white, background) >= contrast(_ink, background) ? Colors.white : _ink;

  /// [fill], darkened or lightened just enough (toward the side its label already reads best on) for that label to
  /// reach [ratio] — WCAG AA for text. Mid-tone hues fall short with both white and ink labels.
  static Color readableFill(Color fill, {double ratio = 4.5}) {
    final hsl = HSLColor.fromColor(fill);
    final darker = readableOn(fill) == Colors.white;
    var color = fill;
    for (var step = 1; step <= 50 && contrast(color, readableOn(color)) < ratio; step++) {
      color = hsl.withLightness((hsl.lightness + (darker ? -0.01 : 0.01) * step).clamp(0.0, 1.0)).toColor();
    }
    return color;
  }

  /// [color], darkened until it and white reach [ratio] against each other: a course hue that carries a white glyph,
  /// or that is drawn on white (3:1, the contrast asked of graphics).
  static Color againstWhite(Color color, {double ratio = 3}) {
    var hsl = HSLColor.fromColor(color);
    while (contrast(Colors.white, hsl.toColor()) < ratio && hsl.lightness > 0.05) {
      hsl = hsl.withLightness(hsl.lightness - 0.02);
    }
    return hsl.toColor();
  }

  /// The accent of [track]. Actions, selection and progress are always the brand purple, whatever the course, so
  /// every screen reads as one product; the course's own hues ([lantern], from its cover recipe) only tint artwork:
  /// its cover, scene lanterns, a decorative gradient. With no course yet (the first run), the lanterns are the brand's.
  static CourseAccent forTrack(CourseTrackInfo? track, {bool isDark = false}) {
    final base = isDark ? LangQuestColors.dark : LangQuestColors.light;
    if (track == null) {
      return CourseAccent(
        trackId: null,
        hues: const [248.0, 191.0, 33.0],
        lantern: base.lantern,
        primary: base.accent,
        primaryStrong: base.accentStrong,
        primarySoft: base.accentSoft,
        onPrimary: base.onAccent,
        primaryText: base.accentText,
        ring: base.accent,
        tinted: false,
      );
    }

    final h1 = track.cover.hue;
    final h2 = track.cover.hue2;
    final h3 = (track.cover.hue + 150.0 + track.cover.variant * 12.0) % 360.0;
    // Softer than the old Night Market glow: artwork accents, not neon.
    final sat = isDark ? 0.70 : 0.66;
    final lit = isDark ? 0.64 : 0.58;

    return CourseAccent(
      trackId: track.id,
      hues: [h1, h2, h3],
      lantern: [hslToColor(h1, sat, lit), hslToColor(h2, sat, lit), hslToColor(h3, sat, lit)],
      primary: base.accent,
      primaryStrong: base.accentStrong,
      primarySoft: base.accentSoft,
      onPrimary: base.onAccent,
      primaryText: base.accentText,
      ring: base.accent,
      tinted: true,
    );
  }

  /// The darker edge under a tactile button of [fill] (its "depth").
  static Color edgeOf(Color fill) {
    final hsl = HSLColor.fromColor(fill);
    return hsl.withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0)).withSaturation((hsl.saturation * 0.95).clamp(0.0, 1.0)).toColor();
  }
}
