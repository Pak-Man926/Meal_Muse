import "package:material_ui/material_ui.dart";
import 'package:meal_muse/src/core/themes/colors.dart';
import 'package:meal_muse/src/core/themes/text_styles.dart';

class AppTheme {
  static final saffronLightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    primaryColor: LightAppColors.primary,
    scaffoldBackgroundColor: LightAppColors.surface,
    dividerColor: LightAppColors.glassBorder,

    colorScheme:
        ColorScheme.fromSeed(
          seedColor: LightAppColors.primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: LightAppColors.primary,
          onPrimary: Colors.white,
          surface: LightAppColors.surface,
          onSurface: LightAppColors.charcoal,
          onSurfaceVariant: LightAppColors.mutedText,
          surfaceContainerLow: LightAppColors.bone,
          surfaceContainer: LightAppColors.bone,
          surfaceContainerLowest:
              LightAppColors.glassBorder, // Crucial for Search Bars/Cards
          outlineVariant: LightAppColors.glassBorder,
        ),

    // Implementing the "No-Line" Rule for Inputs
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: LightAppColors.bone,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8), // rounded-lg
        borderSide: BorderSide.none, // No-line rule
      ),
    ),

    textTheme: TextTheme(
      headlineMedium: LightAppTextStyles.sectionHeader,
      titleLarge: LightAppTextStyles.pageTitle,
      bodyLarge: LightAppTextStyles.bodyText,
      labelMedium: LightAppTextStyles.labelMuted,
    ),

    // Implementing the "Fill-Shift" Bottom Nav
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent, // We'll use Glassmorphism in the UI
      indicatorColor: LightAppColors.primary.withValues(alpha: 0.2),
    ),
  );

  static final saffronDarkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    primaryColor: DarkAppColors.primary,
    scaffoldBackgroundColor: DarkAppColors.surface,
    dividerColor: DarkAppColors.outlineVariant,

    colorScheme:
        ColorScheme.fromSeed(
          seedColor: DarkAppColors.primary,
          brightness: Brightness.dark,
        ).copyWith(
          primary: DarkAppColors.primary,
          onPrimary: DarkAppColors.onPrimary,
          primaryContainer: DarkAppColors.primaryContainer,
          secondary: DarkAppColors.secondary,
          tertiary: DarkAppColors.tertiary,
          surface: DarkAppColors.surface,
          surfaceBright: DarkAppColors.surfaceBright,
          onSurface: DarkAppColors.onSurface,
          onSurfaceVariant: DarkAppColors.onSurfaceVariant,
          surfaceContainerLowest:
              DarkAppColors.containerLowest, // Crucial for Search Bars/Cards
          surfaceContainerLow: DarkAppColors.containerLow,
          surfaceContainer: DarkAppColors.container,
          surfaceContainerHigh: DarkAppColors.containerHigh,
          surfaceContainerHighest: DarkAppColors.containerHighest,
          outline: DarkAppColors.outline,
          outlineVariant: DarkAppColors.outlineVariant,
        ),

    // Implementing the "No-Line" Rule for Inputs
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: DarkAppColors.containerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8), // rounded-lg
        borderSide: BorderSide.none, // No-line rule
      ),
    ),

    textTheme: TextTheme(
      headlineMedium: DarkAppTextStyles.sectionHeader,
      titleLarge: DarkAppTextStyles.pageTitle,
      bodyLarge: DarkAppTextStyles.bodyText,
      labelMedium: DarkAppTextStyles.labelMuted,
    ),

    // Implementing the "Fill-Shift" Bottom Nav
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent, // We'll use Glassmorphism in the UI
      indicatorColor: DarkAppColors.primary.withValues(alpha: 0.2),
    ),
  );
}
