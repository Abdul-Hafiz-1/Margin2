import 'package:flutter/material.dart';
import 'colors.dart';

/// A 4pt-based spacing scale. Larger steps are used for page rhythm, smaller
/// ones for grouping. Components should prefer space over extra containers.
class MarginSpacing {
  static const double xxs = 2.0;
  static const double xs = 4.0;
  static const double s = 8.0;
  static const double sm = 12.0;
  static const double m = 16.0;
  static const double ml = 20.0;
  static const double l = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;
  static const double xxxl = 64.0;
}

class MarginRadii {
  static const double xs = 8.0;
  static const double button = 14.0;
  static const double input = 14.0;
  static const double card = 18.0;
  static const double cardLarge = 22.0;
  static const double sheet = 26.0;
  static const double pill = 999.0;

  static BorderRadius get buttonRadius => BorderRadius.circular(button);
  static BorderRadius get inputRadius => BorderRadius.circular(input);
  static BorderRadius get cardRadius => BorderRadius.circular(card);
  static BorderRadius get cardLargeRadius => BorderRadius.circular(cardLarge);
  static BorderRadius get sheetRadius => const BorderRadius.vertical(top: Radius.circular(sheet));
  static BorderRadius get pillRadius => BorderRadius.circular(pill);
}

class MarginBorders {
  static Border defaultBorder = Border.all(color: MarginColors.border, width: 1.0);
  static Border lightBorder = Border.all(color: MarginColors.borderLight, width: 1.0);
  static Border subtleBorder = Border.all(color: MarginColors.borderSubtle, width: 1.0);
  static Border activeLavender = Border.all(color: MarginColors.lavender.withValues(alpha: 0.55), width: 1.2);
}

class MarginShadows {
  static List<BoxShadow> ambientGlow = [
    BoxShadow(
      color: MarginColors.lavender.withValues(alpha: 0.06),
      blurRadius: 32,
      offset: const Offset(0, 12),
      spreadRadius: -8,
    ),
  ];

  static List<BoxShadow> card = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.22),
      blurRadius: 18,
      offset: const Offset(0, 6),
      spreadRadius: -4,
    ),
  ];

  static List<BoxShadow> soft = card;

  static List<BoxShadow> subtle = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.18),
      blurRadius: 10,
      offset: const Offset(0, 3),
      spreadRadius: -2,
    ),
  ];

  static List<BoxShadow> floating = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.38),
      blurRadius: 32,
      offset: const Offset(0, 12),
      spreadRadius: -6,
    ),
  ];

  static List<BoxShadow> captureGlow = [
    BoxShadow(
      color: const Color(0xFF8A6FE8).withValues(alpha: 0.18),
      blurRadius: 48,
      offset: const Offset(0, 18),
      spreadRadius: -10,
    ),
  ];
}

/// Consistent, purposeful motion. Every helper collapses to zero when the
/// platform asks for reduced motion.
class MarginMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 320);
  static const Curve curve = Curves.easeOutCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration duration(BuildContext context, Duration base) =>
      reduced(context) ? Duration.zero : base;
}
