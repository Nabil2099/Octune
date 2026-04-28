import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

ThemeData buildAppTheme() {
  const colorScheme = ColorScheme.dark(
    surface: AppColors.surface,
    surfaceContainer: AppColors.surfaceContainer,
    primary: AppColors.raspberry,
    onPrimary: Colors.white,
    secondary: AppColors.midWater,
    onSecondary: AppColors.brightLight,
    onSurface: AppColors.brightLight,
    outline: AppColors.shadowGrey,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.surface,
    cardTheme: CardThemeData(
      // ← CardThemeData NOT CardTheme
      color: AppColors.deepWater,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface.withValues(alpha: 0.96),
      indicatorColor: AppColors.raspberry,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.raspberry,
      inactiveTrackColor: AppColors.brightLight.withValues(alpha: 0.15),
      thumbColor: Colors.white,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: SliderComponentShape.noOverlay,
      trackHeight: 4,
    ),
    fontFamily: 'DMSans',
    textTheme: AppTextStyles.textTheme(ThemeData.dark().textTheme),
  );
}

ThemeData buildDynamicThemeFromSeed(Color seed) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: Brightness.dark,
  ).copyWith(
    surface: AppColors.surface,
    surfaceContainer: AppColors.surfaceContainer,
    onSurface: AppColors.brightLight,
  );

  return buildAppTheme().copyWith(
    colorScheme: colorScheme,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface.withValues(alpha: 0.96),
      indicatorColor: colorScheme.primary,
    ),
  );
}
