import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/mixtape_feedback_repository.dart';
import '../../../providers/history_provider.dart';
import '../../../providers/now_playing_provider.dart';
import '../../../providers/playlist_provider.dart';
import '../../../providers/recommendation_provider.dart';
import '../../../providers/song_provider.dart';
import '../../../services/ml/recommendation_engine.dart';
import '../../widgets/playlist_card.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_tile.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Library'),
          actions: [
            IconButton.filled(
              onPressed: () {
                ref.read(musicRecommendationsProvider.notifier).refresh();
              },
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh Mixtape',
            ),
            IconButton.filledTonal(
              onPressed: () async {
                final controller = TextEditingController();
                final name = await showDialog<String>(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        title: const Text('Create Playlist'),
                        content: TextField(
                          controller: controller,
                          decoration: const InputDecoration(
                            hintText: 'Playlist name',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed:
                                () => Navigator.of(
                                  context,
                                ).pop(controller.text.trim()),
                            child: const Text('Create'),
                          ),
                        ],
                      ),
                );

                final playlistName = (name ?? '').trim();
                if (playlistName.isEmpty) return;
                await ref
                    .read(playlistMutationsProvider.notifier)
                    .create(playlistName);
              },
              icon: const Icon(Icons.playlist_add_rounded),
            ),
            const SizedBox(width: 8),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Mixtape'),
              Tab(text: 'Favorites'),
              Tab(text: 'Playlists'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_MixtapeTab(), _FavoritesTab(), _PlaylistsTab()],
        ),
      ),
    );
  }
}

class _MixtapeTab extends ConsumerWidget {
  const _MixtapeTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentlyPlayed = ref.watch(recentlyPlayedSongsProvider).value;
    final youtubeSeeds =
        (recentlyPlayed ?? const <Song>[])
            .where((song) => song.isYoutube)
            .take(5)
            .toList();

    if (youtubeSeeds.isEmpty) {
      return const _CenteredMessage(
        message: 'Play a few YouTube songs to build your Mixtape.',
      );
    }

    final recommendationsAsync = ref.watch(musicRecommendationsProvider);
    final feedback = ref.watch(mixtapeFeedbackProvider).value ?? const [];
    final likedById = {for (final item in feedback) item.youtubeId: item.liked};

    return recommendationsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:
          (error, _) => Center(child: Text('Failed to build Mixtape: $error')),
      data: (recommendations) {
        if (recommendations.isEmpty) {
          return const _CenteredMessage(
            message:
                'Tap refresh to build a Mixtape from your recent YouTube songs.',
          );
        }

        final queue =
            recommendations
                .map((recommendation) => recommendation.song)
                .toList();

        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 120),
          itemCount: recommendations.length,
          itemBuilder: (context, index) {
            final recommendation = recommendations[index];
            return _MixtapeTile(
              recommendation: recommendation,
              isLiked:
                  likedById[recommendation.song.youtubeId ??
                      recommendation.song.id] ??
                  false,
              onTap: () {
                ref
                    .read(nowPlayingProvider.notifier)
                    .playSong(
                      recommendation.song,
                      queue,
                      origin: PlaybackOrigin.mixtape,
                    );
              },
              onLike: () {
                ref
                    .read(mixtapeFeedbackRepositoryProvider)
                    .toggleLike(recommendation.song);
              },
            );
          },
        );
      },
    );
  }
}

class _MixtapeTile extends StatelessWidget {
  const _MixtapeTile({
    required this.recommendation,
    required this.isLiked,
    required this.onTap,
    required this.onLike,
  });

  final Recommendation recommendation;
  final bool isLiked;
  final VoidCallback onTap;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final song = recommendation.song;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: SongArtwork(imageUrl: song.thumbnailUrl, isYoutube: true),
      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            recommendation.reason,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.raspberry),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onLike,
            icon: Icon(
              isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            ),
            color: isLiked ? Theme.of(context).colorScheme.primary : null,
            tooltip: isLiked ? 'Liked for Mixtape' : 'Like for Mixtape',
          ),
          const Icon(Icons.auto_awesome_rounded),
        ],
      ),
    );
  }
}

class _FavoritesTab extends ConsumerWidget {
  const _FavoritesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoriteSongsAsync = ref.watch(favoriteSongsProvider);
    return favoriteSongsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:
          (error, _) => Center(child: Text('Failed to load favorites: $error')),
      data: (favorites) {
        if (favorites.isEmpty) {
          return const _CenteredMessage(message: 'No favorite songs yet.');
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 120),
          itemCount: favorites.length,
          itemBuilder: (context, index) {
            final song = favorites[index];
            return SongTile(
              song: song,
              onTap: () {
                ref.read(nowPlayingProvider.notifier).playSong(song, favorites);
              },
            );
          },
        );
      },
    );
  }
}

class _PlaylistsTab extends ConsumerWidget {
  const _PlaylistsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistsProvider);
    return playlistsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:
          (error, _) => Center(child: Text('Failed to load playlists: $error')),
      data: (playlists) {
        if (playlists.isEmpty) {
          return const _CenteredMessage(message: 'Create your first playlist.');
        }

        return ListView(
          padding: const EdgeInsets.only(bottom: 120),
          children:
              playlists.map((playlist) {
                return PlaylistCard(
                  title: playlist.name,
                  count: playlist.songIds.length,
                  onTap: () => context.push('/playlist/${playlist.id}'),
                );
              }).toList(),
        );
      },
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
