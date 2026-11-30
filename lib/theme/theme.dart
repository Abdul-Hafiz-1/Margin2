import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'colors.dart';
import 'spacing.dart';
import 'typography.dart';

class MarginTheme {
  static ThemeData get darkTheme => lightTheme;

  static ThemeData get lightTheme {
    const scheme = ColorScheme.light(
      primary: MarginColors.lavender,
      onPrimary: MarginColors.textOnAccent,
      primaryContainer: MarginColors.lavenderWash,
      onPrimaryContainer: MarginColors.textPrimary,
      secondary: MarginColors.peach,
      onSecondary: MarginColors.textOnAccent,
      secondaryContainer: MarginColors.lavenderWash,
      onSecondaryContainer: MarginColors.textPrimary,
      tertiary: MarginColors.mint,
      onTertiary: MarginColors.textOnAccent,
      surface: MarginColors.surface,
      onSurface: MarginColors.textPrimary,
      surfaceContainerHighest: MarginColors.surfaceHigh,
      onSurfaceVariant: MarginColors.textSecondary,
      outline: MarginColors.borderLight,
      outlineVariant: MarginColors.border,
      error: MarginColors.error,
      onError: Colors.white,
      shadow: Color(0x141C1917),
      scrim: Color(0x661C1917),
      inverseSurface: MarginColors.textPrimary,
      onInverseSurface: MarginColors.canvas,
      inversePrimary: MarginColors.lavenderDeep,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: MarginColors.canvas,
      canvasColor: MarginColors.canvas,
      primaryColor: MarginColors.lavender,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );

    final textTheme = TextTheme(
      displayLarge: MarginTypography.displayHero,
      displayMedium: MarginTypography.displayLarge,
      displaySmall: MarginTypography.displayMedium,
      headlineLarge: MarginTypography.displaySmall,
      headlineMedium: MarginTypography.headingLarge,
      headlineSmall: MarginTypography.headingMedium,
      titleLarge: MarginTypography.headingMedium,
      titleMedium: MarginTypography.headingSmall,
      titleSmall: MarginTypography.label.copyWith(color: MarginColors.textSecondary),
      bodyLarge: MarginTypography.bodyLarge,
      bodyMedium: MarginTypography.bodyMedium,
      bodySmall: MarginTypography.bodySmall,
      labelLarge: MarginTypography.button,
      labelMedium: MarginTypography.label,
      labelSmall: MarginTypography.caption,
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: const IconThemeData(color: MarginColors.textSecondary, size: 20),
      primaryIconTheme: const IconThemeData(color: MarginColors.textPrimary, size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: MarginColors.canvas,
        foregroundColor: MarginColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 60,
        titleSpacing: 20,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: MarginTypography.headingMedium,
        iconTheme: const IconThemeData(color: MarginColors.textPrimary, size: 21),
        actionsIconTheme: const IconThemeData(color: MarginColors.textSecondary, size: 21),
      ),
      cardTheme: CardThemeData(
        color: MarginColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: MarginRadii.cardRadius,
          side: const BorderSide(color: MarginColors.border, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: const DividerThemeData(
        color: MarginColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MarginColors.surfaceInset,
        hintStyle: MarginTypography.bodyMedium.copyWith(color: MarginColors.textMuted),
        labelStyle: MarginTypography.bodySmall.copyWith(color: MarginColors.textMuted),
        floatingLabelStyle: MarginTypography.bodySmall.copyWith(color: MarginColors.lavender),
        errorStyle: MarginTypography.bodySmall.copyWith(color: MarginColors.error),
        helperStyle: MarginTypography.caption,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: MarginRadii.inputRadius,
          borderSide: const BorderSide(color: MarginColors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: MarginRadii.inputRadius,
          borderSide: const BorderSide(color: MarginColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: MarginRadii.inputRadius,
          borderSide: const BorderSide(color: MarginColors.lavender, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: MarginRadii.inputRadius,
          borderSide: const BorderSide(color: MarginColors.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: MarginRadii.inputRadius,
          borderSide: const BorderSide(color: MarginColors.error, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: MarginRadii.inputRadius,
          borderSide: const BorderSide(color: MarginColors.borderSubtle, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: MarginColors.lavender,
          foregroundColor: MarginColors.textOnAccent,
          disabledBackgroundColor: MarginColors.surfaceHigh,
          disabledForegroundColor: MarginColors.textFaint,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: MarginRadii.buttonRadius),
          textStyle: MarginTypography.button,
          minimumSize: const Size(0, 46),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: MarginColors.lavender,
          foregroundColor: MarginColors.textOnAccent,
          disabledBackgroundColor: MarginColors.surfaceHigh,
          disabledForegroundColor: MarginColors.textFaint,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: MarginRadii.buttonRadius),
          textStyle: MarginTypography.button,
          minimumSize: const Size(0, 46),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: MarginColors.textPrimary,
          side: const BorderSide(color: MarginColors.borderLight, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: MarginRadii.buttonRadius),
          textStyle: MarginTypography.button,
          minimumSize: const Size(0, 46),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: MarginColors.lavender,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: MarginRadii.buttonRadius),
          textStyle: MarginTypography.button,
          minimumSize: const Size(0, 40),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: MarginColors.textSecondary,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: MarginColors.surfaceHigh,
        selectedColor: MarginColors.lavenderWash,
        disabledColor: MarginColors.surfaceInset,
        side: const BorderSide(color: MarginColors.border, width: 1),
        labelStyle: MarginTypography.chip.copyWith(color: MarginColors.textSecondary),
        secondaryLabelStyle: MarginTypography.chip.copyWith(color: MarginColors.textPrimary),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        shape: RoundedRectangleBorder(borderRadius: MarginRadii.pillRadius),
        showCheckmark: false,
        checkmarkColor: MarginColors.lavender,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return MarginColors.textOnAccent;
          return MarginColors.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return MarginColors.lavender;
          return MarginColors.surfaceHover;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return MarginColors.borderLight;
        }),
        overlayColor: WidgetStatePropertyAll(MarginColors.lavender.withValues(alpha: 0.12)),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return MarginColors.lavender;
          return Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(MarginColors.textOnAccent),
        side: const BorderSide(color: MarginColors.textMuted, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        visualDensity: VisualDensity.compact,
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return MarginColors.lavender;
          return MarginColors.textMuted;
        }),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: MarginColors.lavender,
        inactiveTrackColor: MarginColors.surfaceHover,
        thumbColor: MarginColors.lavender,
        overlayColor: MarginColors.lavenderGlow,
        trackHeight: 3,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: MarginColors.lavender,
        linearTrackColor: MarginColors.surfaceHigh,
        circularTrackColor: MarginColors.surfaceHigh,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: MarginColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MarginRadii.cardLarge),
          side: const BorderSide(color: MarginColors.borderLight),
        ),
        titleTextStyle: MarginTypography.headingMedium,
        contentTextStyle: MarginTypography.bodyMedium,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: false,
        constraints: BoxConstraints(maxWidth: 640),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: MarginColors.surfaceHigh,
        contentTextStyle: MarginTypography.bodyMedium.copyWith(color: MarginColors.textPrimary),
        actionTextColor: MarginColors.lavender,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: MarginColors.borderLight),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: MarginColors.surfaceHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: MarginColors.borderLight),
        ),
        textStyle: MarginTypography.caption.copyWith(color: MarginColors.textPrimary),
        waitDuration: const Duration(milliseconds: 450),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: MarginColors.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: MarginColors.borderLight),
        ),
        textStyle: MarginTypography.bodyMedium.copyWith(color: MarginColors.textPrimary),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: MarginColors.textSecondary,
        textColor: MarginColors.textPrimary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        titleTextStyle: MarginTypography.bodyMediumBold,
        subtitleTextStyle: MarginTypography.caption,
        minVerticalPadding: 10,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return MarginColors.surfaceHigh;
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return MarginColors.textPrimary;
            return MarginColors.textMuted;
          }),
          side: WidgetStatePropertyAll(const BorderSide(color: MarginColors.border)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
          textStyle: WidgetStatePropertyAll(MarginTypography.label),
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 13, vertical: 10)),
        ),
      ),
      focusColor: MarginColors.lavender.withValues(alpha: 0.18),
      hoverColor: Colors.white.withValues(alpha: 0.035),
      highlightColor: Colors.white.withValues(alpha: 0.045),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: MarginColors.lavender,
        selectionColor: MarginColors.lavender.withValues(alpha: 0.28),
        selectionHandleColor: MarginColors.lavender,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(MarginColors.borderStrong.withValues(alpha: 0.6)),
        radius: const Radius.circular(8),
        thickness: const WidgetStatePropertyAll(6),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _MarginPageTransitionsBuilder(),
          TargetPlatform.iOS: _MarginPageTransitionsBuilder(),
          TargetPlatform.macOS: _MarginPageTransitionsBuilder(),
          TargetPlatform.windows: _MarginPageTransitionsBuilder(),
          TargetPlatform.linux: _MarginPageTransitionsBuilder(),
        },
      ),
    );
  }
}

class _MarginPageTransitionsBuilder extends PageTransitionsBuilder {
  const _MarginPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
