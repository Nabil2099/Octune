import 'package:flutter/material.dart';

class PlaylistCard extends StatelessWidget {
  const PlaylistCard({
    super.key,
    required this.title,
    required this.count,
    this.onTap,
  });

  final String title;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.queue_music_rounded),
        title: Text(title),
        subtitle: Text('$count songs'),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}
