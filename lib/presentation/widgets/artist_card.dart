import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class ArtistCard extends StatelessWidget {
  const ArtistCard({super.key, required this.name, required this.count});

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.deepWater.withValues(alpha: 0.55),
          ),
          child: const Icon(Icons.person_rounded, color: AppColors.brightLight),
        ),
        title: Text(name),
        subtitle: Text('$count tracks'),
      ),
    );
  }
}
