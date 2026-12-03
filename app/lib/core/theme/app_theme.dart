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

  /// Button height on phones and on larger screens.
  static const double buttonHeightCompact = 44;
  static const double buttonHeightRegular = 48;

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

    // One button for every variant — filled, outlined and text alike — with
    // 12px corners and a semibold label. Tablets and desktops match the site
    // (web/components/ui/Button.tsx): 48px tall, 20px side padding, 15px
    // label, 20px icons. Phones use the size of the buttons in the apps
    // people already use: 44px tall, 16px side padding, 14px label, 18px
    // icons. Flutter still gives them a 48px tap area on phones
    // (MaterialTapTargetSize.padded), so they stay easy to hit.
    final buttonText = textTheme.labelLarge?.copyWith(
      fontSize:
          compact ? DesignTokens.fontButtonCompact : DesignTokens.fontButton,
      fontWeight: FontWeight.w600,
      height: 1.2,
    );
    final buttonHeight = compact ? buttonHeightCompact : buttonHeightRegular;
    final buttonPadding = EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.md : AppSpacing.md + AppSpacing.xs);
    final buttonIconSize = compact ? 18.0 : 20.0;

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
        // 48px fields on phones, 52px on larger screens.
        contentPadding: EdgeInsets.symmetric(
            horizontal: 16, vertical: compact ? 12 : 14),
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
          minimumSize: Size.fromHeight(buttonHeight),
          padding: buttonPadding,
          iconSize: buttonIconSize,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: buttonText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          minimumSize: Size(64, buttonHeight),
          padding: buttonPadding,
          iconSize: buttonIconSize,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: buttonText,
        ),
      ),
      // The site's secondary button: a soft navy-deep/25 outline that firms
      // up to solid navy-deep when pressed or hovered.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.navyDeep,
          minimumSize: Size.fromHeight(buttonHeight),
          padding: buttonPadding,
          iconSize: buttonIconSize,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          textStyle: buttonText,
        ).copyWith(
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? AppColors.border
                  : states.contains(WidgetState.pressed) ||
                          states.contains(WidgetState.hovered) ||
                          states.contains(WidgetState.focused)
                      ? AppColors.navyDeep
                      : AppColors.borderStrong,
            ),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accentDeep,
          iconSize: buttonIconSize,
          textStyle: buttonText,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      // Matches MobilePage's slim bar, so screens with their own AppBar
      // (driver job, sign-off…) line up with the rest: 52px tall, a 48px
      // back button with the title right after it, 17px semibold, mist at
      // rest and white once content scrolls under it.
      appBarTheme: AppBarTheme(
        backgroundColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.scrolledUnder)
              ? AppColors.surface
              : AppColors.scaffold,
        ),
        foregroundColor: AppColors.navyDeep,
        surfaceTintColor: Colors.transparent,
        shadowColor: AppColors.cardShadowStrong,
        elevation: 0,
        scrolledUnderElevation: 1,
        toolbarHeight: 52,
        leadingWidth: 48,
        titleSpacing: 0,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontSize: compact ? DesignTokens.fontBarCompact : DesignTokens.fontBar,
          color: AppColors.navyDeep,
        ),
      ),
      // iOS-style: white thumb on a grey track, accent when on — no outline.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled) &&
                  !states.contains(WidgetState.selected)
              ? AppColors.scaffold
              : AppColors.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith((states) {
          final on = states.contains(WidgetState.selected);
          if (states.contains(WidgetState.disabled)) {
            return on ? AppColors.sky : AppColors.surfaceContainer;
          }
          return on ? AppColors.accent : AppColors.border;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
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
    // Figures stay proportional: Inter's tabular "1" is padded to the width
    // of an "8", which leaves gaps in static values ("R 1 5 1"). Numbers
    // that tick (the shift timer) or line up in columns opt in per widget.
    TextStyle style(
      double size,
      FontWeight weight,
      Color color, {
      required double height,
      double tracking = 0,
    }) =>
        GoogleFonts.inter(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: size * tracking,
        );

    const bold = FontWeight.w700;
    const semibold = FontWeight.w600;
    const medium = FontWeight.w500;
    const regular = FontWeight.w400;
    const heading = AppColors.navyDeep;

    return TextTheme(
      displayLarge: style(display + 8, bold, heading,
          height: 1.15, tracking: -0.025),
      displayMedium: style(display + 4, bold, heading,
          height: 1.2, tracking: -0.02),
      displaySmall: style(display, bold, heading,
          height: 1.2, tracking: -0.02),
      headlineLarge: style(headline + 4, bold, heading,
          height: 1.25, tracking: -0.015),
      headlineMedium: style(headline + 2, bold, heading,
          height: 1.25, tracking: -0.015),
      headlineSmall: style(headline, bold, heading,
          height: 1.3, tracking: -0.01),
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

/// Changing weight on a theme style. google_fonts registers each Inter weight
/// as its own font family (`Inter_regular`, `Inter_700`…), so
/// `style.copyWith(fontWeight: FontWeight.w700)` keeps the regular face and
/// the text does not get heavier. `style.weight(FontWeight.w700)` swaps in
/// the matching face as well.
extension TextStyleWeight on TextStyle {
  TextStyle weight(FontWeight weight) =>
      GoogleFonts.inter(textStyle: this, fontWeight: weight);
}

