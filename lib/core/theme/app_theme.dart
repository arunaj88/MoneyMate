import 'package:flutter/material.dart';

import 'package:money_mate/core/theme/system_ui.dart';

/// Brand palette: forest green, sage and soft green on warm cream, with coin
/// gold kept for small highlights.
class AppColors {
  AppColors._();

  static const Color forest = Color(0xFF1F4A35);
  static const Color forestDeep = Color(0xFF1C3D2D);
  static const Color sage = Color(0xFF87A08B);
  static const Color softGreen = Color(0xFFA9D8A5);
  static const Color gold = Color(0xFFF7B940);

  static const Color lightBackground = Color(0xFFF7F0E2);
  static const Color lightSurface = Color(0xFFFFFDF8);
  static const Color darkBackground = Color(0xFF0F1A14);
  static const Color darkSurface = Color(0xFF17261D);
}

/// Semantic colours that differ between light and dark themes.
///
/// Every text colour here has at least 4.5:1 contrast on the theme's cards.
@immutable
class FinanceColors extends ThemeExtension<FinanceColors> {
  const FinanceColors({
    required this.income,
    required this.expense,
    required this.warning,
    required this.caution,
    required this.hero,
  });

  final Color income;
  final Color expense;
  final Color warning;
  final Color caution;

  /// Background of the forest panels (dashboard header, savings total). Dark in
  /// both themes: draw on it with [onHero], [onHeroMuted] and [accent].
  final Color hero;

  Color get onHero => Colors.white;
  Color get onHeroMuted => const Color(0xFFBFD0BD);

  /// Brand soft green, for highlights on [hero] and the add button.
  Color get accent => AppColors.softGreen;
  Color get onAccent => AppColors.forest;

  static const light = FinanceColors(
    income: Color(0xFF2A7A48),
    expense: Color(0xFFC5302F),
    warning: Color(0xFFA84E08),
    caution: Color(0xFF946200),
    hero: AppColors.forest,
  );

  static const dark = FinanceColors(
    income: Color(0xFF8FD694),
    expense: Color(0xFFFF8A85),
    warning: Color(0xFFFFB454),
    caution: Color(0xFFF2D06B),
    hero: AppColors.forestDeep,
  );

  @override
  FinanceColors copyWith({
    Color? income,
    Color? expense,
    Color? warning,
    Color? caution,
    Color? hero,
  }) => FinanceColors(
    income: income ?? this.income,
    expense: expense ?? this.expense,
    warning: warning ?? this.warning,
    caution: caution ?? this.caution,
    hero: hero ?? this.hero,
  );

  @override
  FinanceColors lerp(FinanceColors? other, double t) {
    if (other == null) return this;
    return FinanceColors(
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      caution: Color.lerp(caution, other.caution, t)!,
      hero: Color.lerp(hero, other.hero, t)!,
    );
  }
}

extension FinanceColorsX on BuildContext {
  FinanceColors get finance =>
      Theme.of(this).extension<FinanceColors>() ?? FinanceColors.light;
}

/// Spacing scale used across the app.
class Spacing {
  Spacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Cards.
  static const double radius = 24;

  /// Fields, tiles and rows inside cards.
  static const double radiusSm = 16;

  /// Forest panels and sheets.
  static const double radiusLg = 32;
}

class AppTheme {
  AppTheme._();

  static final ColorScheme _lightScheme =
      ColorScheme.fromSeed(seedColor: AppColors.forest).copyWith(
        primary: AppColors.forest,
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFFDCEBD6),
        onPrimaryContainer: const Color(0xFF12301F),
        secondary: const Color(0xFF4F7358),
        onSecondary: Colors.white,
        secondaryContainer: const Color(0xFFD5E2D1),
        onSecondaryContainer: const Color(0xFF1E3A28),
        tertiary: const Color(0xFF3F6B7D),
        onTertiary: Colors.white,
        tertiaryContainer: const Color(0xFFD9E8EC),
        onTertiaryContainer: const Color(0xFF143440),
        error: FinanceColors.light.expense,
        onError: Colors.white,
        surface: AppColors.lightSurface,
        onSurface: const Color(0xFF1C2A21),
        onSurfaceVariant: const Color(0xFF56645A),
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: const Color(0xFFFBF6EB),
        surfaceContainer: const Color(0xFFF4EDDF),
        surfaceContainerHigh: const Color(0xFFEFE7D6),
        surfaceContainerHighest: const Color(0xFFE7DECB),
        outline: AppColors.sage,
        outlineVariant: const Color(0xFFDCD5C2),
        inverseSurface: AppColors.forest,
        onInverseSurface: Colors.white,
        inversePrimary: AppColors.softGreen,
      );

  static final ColorScheme _darkScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.forest,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.softGreen,
        onPrimary: const Color(0xFF11301F),
        primaryContainer: const Color(0xFF2B5A41),
        onPrimaryContainer: const Color(0xFFD3ECCE),
        secondary: const Color(0xFFA9C4AC),
        onSecondary: const Color(0xFF15301F),
        secondaryContainer: const Color(0xFF30493A),
        onSecondaryContainer: const Color(0xFFD5E5D3),
        tertiary: const Color(0xFF9CC7D6),
        onTertiary: const Color(0xFF0E303C),
        tertiaryContainer: const Color(0xFF2B5160),
        onTertiaryContainer: const Color(0xFFD9E8EC),
        error: FinanceColors.dark.expense,
        onError: const Color(0xFF3B0608),
        surface: AppColors.darkSurface,
        onSurface: const Color(0xFFF3EEE1),
        onSurfaceVariant: const Color(0xFFA9B8AB),
        surfaceContainerLowest: const Color(0xFF0D1811),
        surfaceContainerLow: const Color(0xFF13211A),
        surfaceContainer: const Color(0xFF1D3026),
        surfaceContainerHigh: const Color(0xFF23382D),
        surfaceContainerHighest: const Color(0xFF2E4639),
        outline: const Color(0xFF7C917F),
        outlineVariant: const Color(0xFF34493C),
        inverseSurface: const Color(0xFFF3EEE1),
        onInverseSurface: AppColors.forest,
        inversePrimary: const Color(0xFF4F7358),
      );

  static ThemeData light() =>
      _build(_lightScheme, AppColors.lightBackground, FinanceColors.light);

  static ThemeData dark() =>
      _build(_darkScheme, AppColors.darkBackground, FinanceColors.dark);

  static ThemeData _build(
    ColorScheme scheme,
    Color background,
    FinanceColors finance,
  ) {
    final brightness = scheme.brightness;
    final isDark = brightness == Brightness.dark;

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      extensions: [finance],
    );
    final text = _textTheme(
      base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
    );

    RoundedRectangleBorder rounded(double radius) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    OutlineInputBorder field([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusSm),
          borderSide: side,
        );
    final buttonText = text.labelLarge?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w700,
    );

    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        // Transparent status bar over the app bar, icons matching the theme.
        systemOverlayStyle: SystemUi.overlayFor(brightness),
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 64,
        titleTextStyle: text.headlineSmall,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: rounded(Spacing.radius),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
        subtitleTextStyle: text.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: finance.accent,
        foregroundColor: finance.onAccent,
        elevation: 3,
        focusElevation: 4,
        hoverElevation: 4,
        highlightElevation: 2,
        shape: rounded(20),
        extendedTextStyle: buttonText,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        border: field(),
        enabledBorder: field(),
        disabledBorder: field(),
        focusedBorder: field(BorderSide(color: scheme.primary, width: 2)),
        errorBorder: field(BorderSide(color: scheme.error, width: 1.5)),
        focusedErrorBorder: field(BorderSide(color: scheme.error, width: 2)),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: const StadiumBorder(),
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outlineVariant, width: 1.5),
          shape: const StadiumBorder(),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.secondary,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        // The outline keeps chips visible on cards and sheets.
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.outlineVariant,
          ),
        ),
        deleteIconColor: scheme.onPrimary,
        showCheckmark: false,
        color: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surface,
        ),
        labelStyle: text.labelLarge?.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.onSurface,
          ),
        ),
        iconTheme: IconThemeData(size: 18, color: scheme.onSurfaceVariant),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.onSurface,
        unselectedLabelColor: scheme.onSurfaceVariant,
        labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        unselectedLabelStyle: text.labelLarge,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: finance.accent, width: 4),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onSecondary
              : scheme.outline,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.secondary
              : scheme.surfaceContainerHigh,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.secondary,
        linearTrackColor: scheme.surfaceContainerHigh,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? scheme.surfaceContainerHigh : scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: rounded(18),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outlineVariant,
        dragHandleSize: const Size(44, 5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(Spacing.radiusLg),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: rounded(28),
        titleTextStyle: text.titleLarge,
      ),
      bannerTheme: MaterialBannerThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        dividerColor: Colors.transparent,
        contentTextStyle: text.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded(Spacing.radiusSm),
        actionTextColor: scheme.inversePrimary,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.6),
        space: 1,
        thickness: 1,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  /// Heavy, tightly set headings and figures over quiet body text. Digits
  /// share one width, so amounts line up in lists and do not jitter while
  /// they animate.
  static TextTheme _textTheme(TextTheme base) {
    // Sizes are explicit because the component themes above use these styles
    // directly, before Flutter fills in the defaults for the locale.
    TextStyle? style(
      TextStyle? s,
      double size,
      FontWeight weight, [
      double spacing = 0,
    ]) => s?.copyWith(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return base.copyWith(
      displaySmall: style(base.displaySmall, 40, FontWeight.w800, -1.2),
      headlineLarge: style(base.headlineLarge, 32, FontWeight.w800, -1),
      headlineMedium: style(base.headlineMedium, 28, FontWeight.w800, -0.8),
      headlineSmall: style(base.headlineSmall, 24, FontWeight.w800, -0.6),
      titleLarge: style(base.titleLarge, 20, FontWeight.w800, -0.4),
      titleMedium: style(base.titleMedium, 17, FontWeight.w700, -0.2),
      titleSmall: style(base.titleSmall, 14, FontWeight.w700),
      bodyLarge: style(base.bodyLarge, 16, FontWeight.w400),
      bodyMedium: style(base.bodyMedium, 14, FontWeight.w400),
      bodySmall: style(base.bodySmall, 12, FontWeight.w400),
      labelLarge: style(base.labelLarge, 14, FontWeight.w600),
      labelMedium: style(base.labelMedium, 12, FontWeight.w500),
      labelSmall: style(base.labelSmall, 11, FontWeight.w500),
    );
  }
}
