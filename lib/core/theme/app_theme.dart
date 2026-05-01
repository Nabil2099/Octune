import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

ThemeData buildAppTheme() {
  const colorScheme = ColorScheme.dark(
    surface: AppColors.backgroundBase,
    surfaceContainer: AppColors.surfaceContainer,
    surfaceContainerHighest: AppColors.surfaceHigh,
    primary: AppColors.raspberry,
    onPrimary: Colors.white,
    secondary: AppColors.midWater,
    onSecondary: AppColors.brightLight,
    onSurface: AppColors.brightLight,
    outline: AppColors.shadowGrey,
    error: AppColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.backgroundBase,
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.brightLight,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: AppColors.backgroundElevated,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.backgroundBase,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColors.backgroundBase,
      modalBarrierColor: Color(0x99000000),
      showDragHandle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: AppColors.surfaceGlass,
      indicatorColor: AppColors.raspberry.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          color: selected ? AppColors.brightLight : AppColors.textMuted,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          fontSize: 12,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? AppColors.raspberry : AppColors.textMuted,
          size: 24,
        );
      }),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.raspberry,
      inactiveTrackColor: AppColors.brightLight.withValues(alpha: 0.12),
      thumbColor: Colors.white,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: SliderComponentShape.noOverlay,
      trackHeight: 4,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.backgroundElevated,
      contentTextStyle: const TextStyle(color: AppColors.brightLight),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceGlass,
      hintStyle: const TextStyle(color: AppColors.textFaint),
      prefixIconColor: AppColors.textMuted,
      suffixIconColor: AppColors.textMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: const BorderSide(color: AppColors.borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(22),
        borderSide: const BorderSide(color: AppColors.raspberry, width: 1.4),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: AppColors.brightLight,
        disabledForegroundColor: AppColors.textFaint,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      labelColor: AppColors.brightLight,
      unselectedLabelColor: AppColors.textMuted,
      labelStyle: const TextStyle(fontWeight: FontWeight.w800),
      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
      indicator: BoxDecoration(
        color: AppColors.raspberry.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceGlass,
      selectedColor: AppColors.raspberry.withValues(alpha: 0.2),
      disabledColor: AppColors.surface.withValues(alpha: 0.4),
      labelStyle: const TextStyle(color: AppColors.brightLight),
      secondaryLabelStyle: const TextStyle(color: AppColors.brightLight),
      side: const BorderSide(color: AppColors.borderSubtle),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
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
    surface: AppColors.backgroundBase,
    surfaceContainer: AppColors.surfaceContainer,
    surfaceContainerHighest: AppColors.surfaceHigh,
    onSurface: AppColors.brightLight,
    error: AppColors.danger,
  );

  return buildAppTheme().copyWith(
    colorScheme: colorScheme,
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: AppColors.surfaceGlass,
      indicatorColor: colorScheme.primary.withValues(alpha: 0.2),
    ),
    sliderTheme: buildAppTheme().sliderTheme.copyWith(
      activeTrackColor: colorScheme.primary,
    ),
    tabBarTheme: buildAppTheme().tabBarTheme.copyWith(
      indicator: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
  );
}
