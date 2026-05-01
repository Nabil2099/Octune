import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class YtBadge extends StatelessWidget {
  const YtBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.24)),
      ),
      child: Text(
        'YT',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: AppColors.danger,
        ),
      ),
    );
  }
}
