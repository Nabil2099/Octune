import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class AlbumCard extends StatelessWidget {
  const AlbumCard({
    super.key,
    required this.title,
    required this.artist,
    required this.count,
  });

  final String title;
  final String artist;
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
            color: AppColors.midWater.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.album_rounded, color: AppColors.brightLight),
        ),
        title: Text(title),
        subtitle: Text('$artist • $count tracks'),
      ),
    );
  }
}
