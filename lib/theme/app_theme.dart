import 'package:material_ui/material_ui.dart';

/// Flat colors only — no gradients, no blur, no soft shadows.
/// Palette approved by the user: natural green + white.
class AppColors {
  static const Color green = Color(0xFF1B8A4B);
  static const Color greenDark = Color(0xFF0B5D3B);
  static const Color greenLight = Color(0xFFEAF6EF);
  static const Color white = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF14301F);
  static const Color muted = Color(0xFF5A7263);
  static const Color border = Color(0xFFD7E8DC);
  static const Color danger = Color(0xFFC0392B);

  // Dark mode (still flat solid colors)
  static const Color darkBg = Color(0xFF0E1F16);
  static const Color darkSurface = Color(0xFF16301F);
  static const Color darkBorder = Color(0xFF24452F);
}

ThemeData buildAppTheme({required bool dark, required double fontScale}) {
  final base = dark ? ThemeData.dark() : ThemeData.light();
  final bg = dark ? AppColors.darkBg : AppColors.white;
  final surface = dark ? AppColors.darkSurface : AppColors.white;
  final borderColor = dark ? AppColors.darkBorder : AppColors.border;
  final textColor = dark ? AppColors.white : AppColors.ink;

  return base.copyWith(
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Cairo'),
    scaffoldBackgroundColor: bg,
    colorScheme: (dark ? const ColorScheme.dark() : const ColorScheme.light())
        .copyWith(
          primary: AppColors.green,
          onPrimary: AppColors.white,
          secondary: AppColors.greenDark,
          surface: surface,
          onSurface: textColor,
          error: AppColors.danger,
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: dark ? AppColors.white : AppColors.greenDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        color: dark ? AppColors.white : AppColors.greenDark,
        fontSize: 19 * fontScale,
        fontWeight: FontWeight.bold,
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: AppColors.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 16 * fontScale,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? AppColors.white : AppColors.greenDark,
        side: BorderSide(color: borderColor),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: dark ? AppColors.darkSurface : AppColors.white,
      selectedColor: AppColors.green,
      side: BorderSide(color: borderColor),
      labelStyle: TextStyle(
        fontFamily: 'Cairo',
        color: textColor,
        fontSize: 14 * fontScale,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: 'Cairo',
        color: AppColors.white,
        fontWeight: FontWeight.bold,
      ),
      showCheckmark: false,
      elevation: 0,
      pressElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? AppColors.darkSurface : AppColors.greenLight,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.green, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      elevation: 0,
      indicatorColor: dark ? AppColors.darkBorder : AppColors.greenLight,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12 * fontScale,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.green,
      linearTrackColor: dark ? AppColors.darkBorder : AppColors.greenLight,
    ),
    dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.white
            : AppColors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.green
            : (dark ? AppColors.darkBorder : AppColors.greenLight),
      ),
      trackOutlineColor: WidgetStatePropertyAll(borderColor),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.greenDark,
      contentTextStyle: TextStyle(
        fontFamily: 'Cairo',
        color: AppColors.white,
        fontSize: 14 * fontScale,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? AppColors.white : AppColors.greenDark,
        textStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 15 * fontScale,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        color: textColor,
        fontSize: 16 * fontScale,
        fontWeight: FontWeight.w600,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Cairo',
        color: dark ? Colors.white70 : AppColors.muted,
        fontSize: 13 * fontScale,
      ),
    ),
    textTheme: _scaledTextTheme(base.textTheme, fontScale, textColor),
  );
}

/// Scales only styles that have a font size. TextTheme.apply with a
/// fontSizeFactor asserts on styles whose fontSize is null, which made
/// any fontScale != 1.0 throw in debug builds.
TextTheme _scaledTextTheme(TextTheme base, double scale, Color color) {
  TextStyle? s(TextStyle? style) => style?.copyWith(
    fontFamily: 'Cairo',
    color: color,
    fontSize: style.fontSize == null ? null : style.fontSize! * scale,
  );
  return TextTheme(
    displayLarge: s(base.displayLarge),
    displayMedium: s(base.displayMedium),
    displaySmall: s(base.displaySmall),
    headlineLarge: s(base.headlineLarge),
    headlineMedium: s(base.headlineMedium),
    headlineSmall: s(base.headlineSmall),
    titleLarge: s(base.titleLarge),
    titleMedium: s(base.titleMedium),
    titleSmall: s(base.titleSmall),
    bodyLarge: s(base.bodyLarge),
    bodyMedium: s(base.bodyMedium),
    bodySmall: s(base.bodySmall),
    labelLarge: s(base.labelLarge),
    labelMedium: s(base.labelMedium),
    labelSmall: s(base.labelSmall),
  );
}
