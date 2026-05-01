import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static TextTheme textTheme(TextTheme base) {
    return base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        color: AppColors.brightLight,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: AppColors.brightLight,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors.brightLight,
      ),
      bodyLarge: base.bodyLarge?.copyWith(color: AppColors.brightLight),
      bodyMedium: base.bodyMedium?.copyWith(
        color: AppColors.brightLight.withValues(alpha: 0.9),
      ),
      bodySmall: base.bodySmall?.copyWith(color: AppColors.textMuted),
      labelLarge: base.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors.brightLight,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.textMuted,
      ),
      labelSmall: base.labelSmall?.copyWith(
        color: AppColors.textFaint,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
