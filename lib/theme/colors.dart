import 'package:flutter/material.dart';

/// MARGIN's colour system.
///
/// A light, warm editorial workspace: a near-white warm neutral canvas, soft
/// neutral surface layers, dark charcoal text with strong contrast, and a
/// restrained burnt-coral accent reserved for primary actions and selection.
/// Semantic greens, blues and reds appear only when they communicate status.
class MarginColors {
  // ── Foundations ──────────────────────────────────────────────────────────
  static const Color canvas = Color(0xFFFAF9F7);
  static const Color canvasRaised = Color(0xFFF4F1EC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceHigh = Color(0xFFF3EFE8);
  static const Color surfaceHover = Color(0xFFEAE4DA);
  static const Color surfaceInset = Color(0xFFF2EFE9);

  static const Color background = canvas;
  static const Color elevated = surfaceHigh;
  static const Color surfaceHighlight = surfaceHover;

  // ── Lines and separators ─────────────────────────────────────────────────
  static const Color border = Color(0xFFE5DFD5);
  static const Color borderLight = Color(0xFFD6CFC3);
  static const Color borderSubtle = Color(0xFFEEEAE2);
  static const Color borderStrong = Color(0xFFB8B0A2);

  // ── Interaction accent (restrained burnt-coral) ──────────────────────────
  static const Color accent = Color(0xFFD95D39);
  static const Color lavender = accent;
  static const Color lavenderMuted = Color(0xFFE07A5F);
  static const Color lavenderGlow = Color(0x22D95D39);
  static const Color lavenderDeep = Color(0xFFB84726);
  static const Color lavenderWash = Color(0xFFFCEEE9);
  static const Color lavenderGhost = Color(0xFFFDF6F3);

  // ── Meaning ──────────────────────────────────────────────────────────────
  static const Color peach = Color(0xFFD95D39);
  static const Color peachMuted = Color(0xFFB84726);
  static const Color peachGlow = Color(0x22D95D39);
  static const Color coral = peach;

  static const Color mint = Color(0xFF1F7A5A);
  static const Color mintMuted = Color(0xFF176046);
  static const Color mintGlow = Color(0x221F7A5A);

  static const Color butter = Color(0xFFB45309);
  static const Color sky = Color(0xFF2563EB);
  static const Color skyMuted = Color(0xFF1D4ED8);

  // ── Type ─────────────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF1C1917);
  static const Color textSecondary = Color(0xFF57534E);
  static const Color textMuted = Color(0xFF78716C);
  static const Color textFaint = Color(0xFFA8A29E);
  static const Color textOnAccent = Color(0xFFFFFFFF);

  // ── Status ───────────────────────────────────────────────────────────────
  static const Color success = mint;
  static const Color warning = butter;
  static const Color error = Color(0xFFC53030);
  static const Color info = sky;

  // ── Compatibility aliases ────────────────────────────────────────────────
  static const Color purple = accent;
  static const Color purpleDark = lavenderDeep;
  static const Color purpleLight = Color(0xFFF5D5CB);
  static const Color softPeach = peach;
  static const Color cream = canvas;
  static const Color surfaceWhite = surface;
  static const Color surfaceWarm = surfaceHigh;
  static const Color lavenderSoft = lavenderWash;
  static const Color mintLight = Color(0xFFE8F5EF);
  static const Color butterLight = Color(0xFFFEF3C7);
  static const Color skyLight = Color(0xFFEFF6FF);

  // ── Gradients (used sparingly) ───────────────────────────────────────────
  static const LinearGradient splashGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFDF6F3), canvas],
  );

  static const LinearGradient bloomHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFDF6F3), surface, Color(0xFFF6F2EC)],
  );

  static const LinearGradient lavenderGlowGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE07A5F), Color(0xFFD95D39)],
  );

  static const LinearGradient peachGlowGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE58A6E), Color(0xFFD95D39)],
  );

  static const LinearGradient mintGlowGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2E9570), Color(0xFF1F7A5A)],
  );

  /// A quiet capture gradient. It is used only around the primary voice
  /// moment, never as a page background.
  static const LinearGradient captureGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFDF3EF), Color(0xFFFAF6F2), Color(0xFFFFFFFF)],
  );

  // Glass tokens (used only for floating navigation, command bars and sheets)
  static Color glassTint = const Color(0xFFFFFFFF).withValues(alpha: 0.86);
  static Color glassBorder = const Color(0xFF1C1917).withValues(alpha: 0.08);
  static Color glassHighlight = const Color(0xFFFFFFFF).withValues(alpha: 0.65);
}
