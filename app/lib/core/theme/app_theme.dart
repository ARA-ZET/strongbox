import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_radius.dart';
import 'app_spacing.dart';
import 'tokens.g.dart';

/// StrongBox ThemeData — mirrors the marketing site (web/): Inter typography,
/// navy grounds with a blue accent, 12px cards and buttons, 8px inputs on a
/// mist fill, navy-tinted "tactile" shadows.
///
/// Two type scales share one theme: [light] (tablet / desktop) and [compact]
/// (phones, width < [compactBreakpoint]). `ResponsiveTheme` picks between
/// them, so screens keep using `textTheme.displaySmall` etc. and get the right
/// size for the device.
class AppTheme {
  AppTheme._();

  /// Widths below this use the [compact] type scale (Material "compact"
  /// window class — every phone in portrait).
  static const double compactBreakpoint = 600;

  /// Web `shadow-tactile`.
  static const cardShadow = BoxShadow(
    blurRadius: 20,
    color: AppColors.cardShadow,
    offset: Offset(0, 4),
  );

  /// Tablet / desktop theme.
  static final ThemeData light = _build(compact: false);

  /// Phone theme: smaller page titles and headings, shorter nav bar, dialogs
  /// that use the full width.
  static final ThemeData compact = _build(compact: true);

  static ThemeData _build({required bool compact}) {
    final textTheme = _textTheme(compact: compact);

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.scaffold,
      colorScheme: const ColorScheme.light(
        primary: AppColors.accent,
        onPrimary: AppColors.onAccent,
        primaryContainer: AppColors.skyTint,
        onPrimaryContainer: AppColors.accentDeep,
        secondary: AppColors.navy,
        onSecondary: Colors.white,
        secondaryContainer: AppColors.skyTint,
        onSecondaryContainer: AppColors.accentDeep,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        surfaceContainerHighest: AppColors.surfaceContainer,
        outline: AppColors.textHint,
        outlineVariant: AppColors.border,
        error: AppColors.statusError,
        onError: Colors.white,
      ),
      textTheme: textTheme,
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.md,
          side: BorderSide(color: AppColors.border),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.scaffold,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.accentDeep, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.statusError),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.statusError, width: 2),
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.textHint),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          elevation: 0,
          minimumSize: const Size.fromHeight(48),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          minimumSize: const Size(64, 48),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.navy,
          side: const BorderSide(color: AppColors.navy, width: 1.5),
          minimumSize: const Size.fromHeight(48),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accentDeep,
          textStyle: textTheme.labelLarge,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.navyDeep,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle:
            textTheme.titleMedium?.copyWith(color: AppColors.textPrimary),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accent
              : Colors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(AppColors.onAccent),
        side: const BorderSide(color: AppColors.border, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.skyTint,
        // Material's 80px bar is tall for a phone; 64 keeps a 48px+ target.
        height: compact ? 64 : 72,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? AppColors.accentDeep
                : AppColors.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.labelMedium?.copyWith(
            color: states.contains(WidgetState.selected)
                ? AppColors.accentDeep
                : AppColors.textSecondary,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.skyTint,
        side: const BorderSide(color: AppColors.border),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.pill),
        labelStyle: compact
            ? textTheme.labelLarge?.copyWith(fontSize: 13)
            : textTheme.labelLarge,
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 2, vertical: 2)
            : null,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
        linearTrackColor: AppColors.surfaceContainer,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.navyDeep,
        actionTextColor: AppColors.sky,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
        contentTextStyle:
            textTheme.bodyMedium?.copyWith(color: AppColors.onNavy),
      ),
      // Phone action sheets (e.g. "New order"): white, rounded top, grab
      // handle — the native pattern instead of a popup menu.
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: AppColors.overlay,
        showDragHandle: true,
        dragHandleColor: AppColors.border,
        dragHandleSize: Size(36, 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.lg),
        titleTextStyle: textTheme.headlineSmall,
        // Material's 40px side inset wastes a fifth of a phone screen.
        insetPadding: compact
            ? const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.lg)
            : null,
      ),
    );
  }

  /// Inter type scale (tokens: `font.size` / `font.sizeCompact`):
  ///
  /// | role     | style         | desktop       | phone         |
  /// |----------|---------------|---------------|---------------|
  /// | Display  | displaySmall  | 28 Bold       | 24 Bold       |
  /// | Headline | headlineSmall | 22 Bold       | 18 Bold       |
  /// | Title    | titleMedium   | 16 SemiBold   | 16 SemiBold   |
  /// | Label    | labelLarge    | 14 Medium     | 14 Medium     |
  /// | Body     | bodyMedium    | 14 Regular    | 14 Regular    |
  /// | Caption  | bodySmall     | 12 Regular    | 12 Regular    |
  ///
  /// Every style is set explicitly: anything left null falls back to
  /// Material's defaults (e.g. a 45px displayMedium, 0.5px label tracking),
  /// which read oversized and loose in Inter.
  static TextTheme _textTheme({required bool compact}) {
    final display =
        compact ? DesignTokens.fontDisplayCompact : DesignTokens.fontDisplay;
    final headline =
        compact ? DesignTokens.fontHeadlineCompact : DesignTokens.fontHeadline;
    final title =
        compact ? DesignTokens.fontTitleCompact : DesignTokens.fontTitle;
    final label =
        compact ? DesignTokens.fontLabelCompact : DesignTokens.fontLabel;
    final body = compact ? DesignTokens.fontBodyCompact : DesignTokens.fontBody;
    final caption =
        compact ? DesignTokens.fontCaptionCompact : DesignTokens.fontCaption;

    // Inter is drawn for 0 tracking at text sizes; large sizes tighten
    // slightly, as the site's headings do (Tailwind `tracking-tight`).
    // Display and headline sizes carry the big numbers (R845, 5 items):
    // tabular figures keep them from shifting as values change.
    TextStyle style(
      double size,
      FontWeight weight,
      Color color, {
      required double height,
      double tracking = 0,
      bool tabular = false,
    }) =>
        GoogleFonts.inter(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: size * tracking,
          fontFeatures:
              tabular ? const [FontFeature.tabularFigures()] : null,
        );

    const bold = FontWeight.w700;
    const semibold = FontWeight.w600;
    const medium = FontWeight.w500;
    const regular = FontWeight.w400;
    const heading = AppColors.navyDeep;

    return TextTheme(
      displayLarge: style(display + 8, bold, heading,
          height: 1.15, tracking: -0.025, tabular: true),
      displayMedium: style(display + 4, bold, heading,
          height: 1.2, tracking: -0.02, tabular: true),
      displaySmall: style(display, bold, heading,
          height: 1.2, tracking: -0.02, tabular: true),
      headlineLarge: style(headline + 4, bold, heading,
          height: 1.25, tracking: -0.015, tabular: true),
      headlineMedium: style(headline + 2, bold, heading,
          height: 1.25, tracking: -0.015, tabular: true),
      headlineSmall: style(headline, bold, heading,
          height: 1.3, tracking: -0.01, tabular: true),
      titleLarge: style(title + 2, semibold, heading, height: 1.35),
      titleMedium: style(title, semibold, heading, height: 1.4),
      titleSmall: style(title - 2, semibold, heading, height: 1.4),
      bodyLarge: style(body + 2, regular, AppColors.textPrimary, height: 1.5),
      bodyMedium: style(body, regular, AppColors.textPrimary, height: 1.45),
      bodySmall: style(caption, regular, AppColors.textSecondary, height: 1.4),
      labelLarge: style(label, medium, AppColors.textPrimary, height: 1.4),
      labelMedium: style(caption, medium, AppColors.textPrimary, height: 1.35),
      labelSmall: style(caption - 1, medium, AppColors.textSecondary,
          height: 1.35, tracking: 0.02),
    );
  }
}
