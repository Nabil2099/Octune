import 'package:flutter/material.dart';

class PlaylistSearchField extends StatelessWidget {
  const PlaylistSearchField({
    super.key,
    required this.controller,
    required this.resultCount,
    required this.totalCount,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final int resultCount;
  final int totalCount;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final filtering = controller.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon:
              onClear == null
                  ? null
                  : IconButton(
                    tooltip: 'Clear playlist search',
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded),
                  ),
          hintText: 'Search this playlist',
          helperText:
              filtering
                  ? '$resultCount of $totalCount songs. Reorder is disabled while filtering.'
                  : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }
}

class PlaylistEmptyState extends StatelessWidget {
  const PlaylistEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  factory PlaylistEmptyState.emptyPlaylist({required bool isSystem}) {
    return PlaylistEmptyState(
      icon: Icons.playlist_add_rounded,
      title: isSystem ? 'No songs found' : 'Build this playlist',
      subtitle:
          isSystem
              ? 'Songs will appear here when your library is available.'
              : 'Tap Add Songs to search your library and YouTube Music.',
    );
  }

  factory PlaylistEmptyState.noMatches() {
    return const PlaylistEmptyState(
      icon: Icons.search_off_rounded,
      title: 'No playlist matches',
      subtitle: 'Try a different title, artist, or album.',
    );
  }

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: theme.colorScheme.primary),
            const SizedBox(height: 14),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
