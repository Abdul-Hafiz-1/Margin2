import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'colors.dart';

/// Two voices: a warm editorial serif for the few moments that deserve
/// personality, and Inter for every dense or functional surface.
class MarginTypography {
  static TextStyle _display(double size, FontWeight weight, {double height = 1.08, double spacing = -0.5}) {
    return GoogleFonts.fraunces(
      fontSize: size,
      fontWeight: weight,
      color: MarginColors.textPrimary,
      height: height,
      letterSpacing: spacing,
    );
  }

  static TextStyle _sans(double size, FontWeight weight, {double height = 1.5, Color color = MarginColors.textPrimary, double spacing = 0}) {
    return GoogleFonts.inter(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: spacing,
    );
  }

  // ── Display / editorial ─────────────────────────────────────────────────
  static TextStyle displayHero = _display(46, FontWeight.w500, height: 1.02, spacing: -1.4);
  static TextStyle displayLarge = _display(36, FontWeight.w500, height: 1.05, spacing: -1.0);
  static TextStyle displayMedium = _display(29, FontWeight.w500, height: 1.1, spacing: -0.7);
  static TextStyle displaySmall = _display(23, FontWeight.w500, height: 1.18, spacing: -0.4);

  static TextStyle headingLarge = _sans(21, FontWeight.w600, height: 1.28, spacing: -0.25);
  static TextStyle headingMedium = _sans(17.5, FontWeight.w600, height: 1.32, spacing: -0.15);
  static TextStyle headingSmall = _sans(15, FontWeight.w600, height: 1.38, spacing: -0.1);

  // ── Navigation / labels ─────────────────────────────────────────────────
  static TextStyle navLabel = _sans(12, FontWeight.w600, height: 1.1, spacing: 0.05);
  static TextStyle button = _sans(14.5, FontWeight.w600, height: 1.2, spacing: 0.05);
  static TextStyle chip = _sans(13, FontWeight.w600, height: 1.2);
  static TextStyle label = _sans(12.5, FontWeight.w600, height: 1.2, spacing: 0.1);
  static TextStyle overline = _sans(11, FontWeight.w600, height: 1.2, spacing: 0.7, color: MarginColors.textMuted);

  // ── Reading and writing ─────────────────────────────────────────────────
  static TextStyle bodyLarge = _sans(16, FontWeight.w400, height: 1.68, color: MarginColors.textPrimary);
  static TextStyle bodyMedium = _sans(14.5, FontWeight.w400, height: 1.58, color: MarginColors.textSecondary);
  static TextStyle bodyMediumBold = _sans(14.5, FontWeight.w600, height: 1.4, color: MarginColors.textPrimary);
  static TextStyle bodySmall = _sans(13, FontWeight.w400, height: 1.5, color: MarginColors.textSecondary);

  static TextStyle metadata = _sans(12, FontWeight.w500, height: 1.35, color: MarginColors.textMuted);
  static TextStyle caption = _sans(12, FontWeight.w500, height: 1.4, color: MarginColors.textMuted);
  static TextStyle micro = _sans(11, FontWeight.w500, height: 1.3, color: MarginColors.textMuted);

  /// Long-form journal body. Deliberately roomy.
  static TextStyle journal = _sans(17, FontWeight.w400, height: 1.78, color: MarginColors.textPrimary, spacing: 0.05);

  /// Numbers in timers, counters and dates.
  static TextStyle numeric = _sans(14, FontWeight.w600, height: 1.2, color: MarginColors.textPrimary).copyWith(
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
