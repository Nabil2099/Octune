import 'package:flutter/material.dart';

import '../../../../core/state/load_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/song.dart';
import '../../../../features/search/application/search_state.dart';
import '../../../widgets/song_tile.dart';
import 'search_inputs.dart';

const _miniPlayerBottomClearance = 132.0;

enum SearchSongAction {
  like,
  notInterested,
  addToPlaylist,
  playNext,
  addToQueue,
  download,
  removeDownload,
}

List<Widget> buildSearchResultSlivers({
  required LoadState<SearchResults> searchState,
  required SearchResults? filteredResults,
  required SearchFilter selectedFilter,
  required bool hasQuery,
  required VoidCallback onRetry,
  required ValueChanged<String> onSuggestionQuery,
  required void Function(String scope, List<Song> songs, Song selected) onPlaySong,
  required Future<void> Function(SearchSongAction action, Song song) onSongAction,
}) {
  return searchState.when(
    loading:
        () => const [
          SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
    error:
        (error, stack) => [
          SliverFillRemaining(
            child: SearchStatus(
              icon: Icons.error_outline_rounded,
              title: 'Search Failed',
              message: error.toString(),
              actionLabel: 'Retry',
              onAction: onRetry,
            ),
          ),
        ],
    data: (rawResults) {
      final results = filteredResults ?? rawResults;
      if (results.local.isEmpty && results.youtube.isEmpty) {
        if (!hasQuery) {
          return [
            SliverToBoxAdapter(
              child: SearchDiscovery(onQuery: onSuggestionQuery),
            ),
          ];
        }
        return const [
          SliverFillRemaining(
            child: SearchStatus(
              icon: Icons.music_off_rounded,
              title: 'No Results',
              message: 'Try searching local files or YouTube Music.',
            ),
          ),
        ];
      }

      return [
        SliverMainAxisGroup(
          slivers: [
            if (results.local.isNotEmpty)
              ResultSection(
                title:
                    selectedFilter == SearchFilter.favorites
                        ? 'Favorites'
                        : 'Local',
                songs: results.local,
                onTap: (song) => onPlaySong('local', results.local, song),
                onAction: onSongAction,
              ),
            if (results.youtube.isNotEmpty)
              ResultSection(
                title: 'YouTube Music',
                songs: results.youtube,
                onTap: (song) => onPlaySong('youtube', results.youtube, song),
                onAction: onSongAction,
              ),
          ],
        ),
      ];
    },
  );
}

class SearchDiscovery extends StatelessWidget {
  const SearchDiscovery({super.key, required this.onQuery});

  final ValueChanged<String> onQuery;

  static const _suggestions = [
    'Chill',
    'Focus',
    'Workout',
    'Night Drive',
    'Energy',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        20,
        18,
        20,
        _miniPlayerBottomClearance,
      ),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surfaceGlass.withValues(alpha: 0.52),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.travel_explore_rounded,
              size: 42,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 14),
            Text('Find your next track', style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Search your local library and YouTube Music, or explore a mood.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  _suggestions.map((query) {
                    return ActionChip(
                      avatar: const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: Text(query),
                      onPressed: () => onQuery(query),
                    );
                  }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class ResultSection extends StatelessWidget {
  const ResultSection({
    super.key,
    required this.title,
    required this.songs,
    required this.onTap,
    required this.onAction,
  });

  final String title;
  final List<Song> songs;
  final ValueChanged<Song> onTap;
  final Future<void> Function(SearchSongAction action, Song song) onAction;

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: SectionTitle(title: '$title (${songs.length})'),
        ),
        SliverList.builder(
          itemCount: songs.length,
          itemBuilder: (context, index) {
            final song = songs[index];
            return SongTile(
              song: song,
              onTap: () => onTap(song),
              trailing: SearchSongMenu(
                song: song,
                onSelected: (action) => onAction(action, song),
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
      ],
    );
  }
}

class SearchSongMenu extends StatelessWidget {
  const SearchSongMenu({
    super.key,
    required this.song,
    required this.onSelected,
  });

  final Song song;
  final ValueChanged<SearchSongAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<SearchSongAction>(
      tooltip: 'Song options',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: onSelected,
      itemBuilder:
          (context) => [
            const PopupMenuItem(
              value: SearchSongAction.like,
              child: _MenuRow(icon: Icons.favorite_border_rounded, text: 'Like'),
            ),
            const PopupMenuItem(
              value: SearchSongAction.notInterested,
              child: _MenuRow(
                icon: Icons.block_rounded,
                text: 'Not interested',
              ),
            ),
            const PopupMenuItem(
              value: SearchSongAction.addToPlaylist,
              child: _MenuRow(
                icon: Icons.playlist_add_rounded,
                text: 'Add to playlist',
              ),
            ),
            const PopupMenuItem(
              value: SearchSongAction.playNext,
              child: _MenuRow(icon: Icons.skip_next_rounded, text: 'Play next'),
            ),
            const PopupMenuItem(
              value: SearchSongAction.addToQueue,
              child: _MenuRow(
                icon: Icons.queue_music_rounded,
                text: 'Add to queue',
              ),
            ),
            if (song.isYoutube && song.cacheStatus == SongCacheStatus.cached)
              const PopupMenuItem(
                value: SearchSongAction.removeDownload,
                child: _MenuRow(
                  icon: Icons.delete_sweep_rounded,
                  text: 'Remove download',
                ),
              )
            else if (song.isYoutube)
              const PopupMenuItem(
                value: SearchSongAction.download,
                child: _MenuRow(icon: Icons.download_rounded, text: 'Download'),
              ),
          ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [Icon(icon, size: 20), const SizedBox(width: 12), Text(text)],
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
      child: Row(
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.92),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class SearchStatus extends StatelessWidget {
  const SearchStatus({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 42,
                color: onSurface.withValues(alpha: 0.58),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: onSurface.withValues(alpha: 0.72),
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
