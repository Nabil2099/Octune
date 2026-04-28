import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static TextTheme textTheme(TextTheme base) {
    return base.copyWith(
      titleLarge: base.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: AppColors.brightLight,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.brightLight,
      ),
      bodyLarge: base.bodyLarge?.copyWith(color: AppColors.brightLight),
      bodyMedium: base.bodyMedium?.copyWith(
        color: AppColors.brightLight.withValues(alpha: 0.9),
      ),
      bodySmall: base.bodySmall?.copyWith(
        color: AppColors.brightLight.withValues(alpha: 0.75),
      ),
      labelSmall: base.labelSmall?.copyWith(letterSpacing: 0.3),
    );
  }
}
