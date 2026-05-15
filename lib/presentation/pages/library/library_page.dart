import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/discovery.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/mixtape_feedback_repository.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/discovery_provider.dart';
import '../../../providers/history_provider.dart';
import '../../../providers/now_playing_provider.dart';
import '../../../providers/playlist_provider.dart';
import '../../../providers/song_provider.dart';
import '../../../services/cache/youtube_cache_service.dart';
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
                ref.read(discoveryDashboardProvider.notifier).refresh();
              },
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh Discovery',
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

    final selectedMode = ref.watch(discoveryModeSelectionProvider);
    final discoveryAsync = ref.watch(discoveryDashboardProvider);
    final feedback = ref.watch(mixtapeFeedbackProvider).value ?? const [];
    final likedById = {for (final item in feedback) item.youtubeId: item.liked};

    return discoveryAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:
          (error, _) =>
              Center(child: Text('Failed to build Discovery: $error')),
      data: (response) {
        if (response.sections.isEmpty) {
          return _DiscoveryEmptyState(
            seeds: youtubeSeeds,
            onRefresh:
                () => ref.read(discoveryDashboardProvider.notifier).refresh(),
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 120),
          children: [
            _CurrentVibeHeader(seeds: youtubeSeeds),
            const SizedBox(height: 12),
            _DiscoveryModeChips(selectedMode: selectedMode),
            const SizedBox(height: 14),
            ...response.sections.map((section) {
              final queue = section.items.map((item) => item.song).toList();
              return _DiscoverySectionView(
                section: section,
                likedById: likedById,
                onPlay: (item) {
                  ref
                      .read(nowPlayingProvider.notifier)
                      .playSong(
                        item.song,
                        queue,
                        origin: PlaybackOrigin.mixtape,
                      );
                },
              );
            }),
          ],
        );
      },
    );
  }
}

class _DiscoveryEmptyState extends StatelessWidget {
  const _DiscoveryEmptyState({required this.seeds, required this.onRefresh});

  final List<Song> seeds;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 28, 14, 120),
      children: [
        _CurrentVibeHeader(seeds: seeds),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Build Discovery'),
        ),
      ],
    );
  }
}

class _CurrentVibeHeader extends StatelessWidget {
  const _CurrentVibeHeader({required this.seeds});

  final List<Song> seeds;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Current Vibe',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Built from your last ${seeds.length} YouTube ${seeds.length == 1 ? 'song' : 'songs'}.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: seeds.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final song = seeds[index];
                return Tooltip(
                  message: '${song.title} • ${song.artist}',
                  child: SongArtwork(
                    imageUrl: song.thumbnailUrl,
                    isYoutube: true,
                    size: 58,
                    borderRadius: 12,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoveryModeChips extends ConsumerWidget {
  const _DiscoveryModeChips({required this.selectedMode});

  final DiscoveryMode selectedMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const modes = [
      DiscoveryMode.freshFinds,
      DiscoveryMode.sameVibe,
      DiscoveryMode.deepCuts,
      DiscoveryMode.mixtape,
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children:
            modes.map((mode) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(mode.label),
                  selected: selectedMode == mode,
                  onSelected: (_) {
                    ref
                        .read(discoveryDashboardProvider.notifier)
                        .refresh(mode: mode);
                  },
                ),
              );
            }).toList(),
      ),
    );
  }
}

class _DiscoverySectionView extends StatelessWidget {
  const _DiscoverySectionView({
    required this.section,
    required this.likedById,
    required this.onPlay,
  });

  final DiscoverySection section;
  final Map<String, bool> likedById;
  final ValueChanged<DiscoveryItem> onPlay;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (section.subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 8),
              child: Text(
                section.subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.66),
                ),
              ),
            )
          else
            const SizedBox(height: 8),
          ...section.items.map((item) {
            return _DiscoveryTile(
              item: item,
              isLiked: likedById[item.song.youtubeId ?? item.song.id] ?? false,
              onPlay: () => onPlay(item),
            );
          }),
        ],
      ),
    );
  }
}

class _DiscoveryTile extends ConsumerWidget {
  const _DiscoveryTile({
    required this.item,
    required this.isLiked,
    required this.onPlay,
  });

  final DiscoveryItem item;
  final bool isLiked;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final song = item.song;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onPlay,
        leading: SongArtwork(
          imageUrl: song.thumbnailUrl,
          isYoutube: true,
          size: 50,
          borderRadius: 10,
        ),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Text(
              item.reason,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: AppColors.raspberry),
            ),
            if (item.badges.isNotEmpty) ...[
              const SizedBox(height: 5),
              Wrap(
                spacing: 5,
                runSpacing: 3,
                children:
                    item.badges.take(3).map((badge) {
                      return Chip(
                        label: Text(badge),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        labelStyle: Theme.of(context).textTheme.labelSmall,
                      );
                    }).toList(),
              ),
            ],
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed:
                  () => ref
                      .read(mixtapeFeedbackRepositoryProvider)
                      .toggleLike(song),
              icon: Icon(
                isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
              ),
              color: isLiked ? Theme.of(context).colorScheme.primary : null,
              tooltip: isLiked ? 'Liked for Discovery' : 'Like for Discovery',
            ),
            PopupMenuButton<_DiscoveryAction>(
              tooltip: 'Discovery actions',
              onSelected: (action) async {
                switch (action) {
                  case _DiscoveryAction.playNext:
                    final manager = await ref.read(
                      audioQueueManagerProvider.future,
                    );
                    await manager.playNext(song);
                  case _DiscoveryAction.addToQueue:
                    final manager = await ref.read(
                      audioQueueManagerProvider.future,
                    );
                    await manager.addToQueue(song);
                  case _DiscoveryAction.notInterested:
                    await ref
                        .read(mixtapeFeedbackRepositoryProvider)
                        .markNotInterested(song);
                }
              },
              itemBuilder:
                  (context) => const [
                    PopupMenuItem(
                      value: _DiscoveryAction.playNext,
                      child: Text('Play next'),
                    ),
                    PopupMenuItem(
                      value: _DiscoveryAction.addToQueue,
                      child: Text('Add to queue'),
                    ),
                    PopupMenuItem(
                      value: _DiscoveryAction.notInterested,
                      child: Text('Not interested'),
                    ),
                  ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _DiscoveryAction { playNext, addToQueue, notInterested }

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
        final downloadableSongs =
            favorites.where((song) => song.isYoutube).toList();
        final canDownload = downloadableSongs.isNotEmpty && !kIsWeb;
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 120),
          itemCount: favorites.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: FilledButton.icon(
                  onPressed:
                      canDownload
                          ? () => _downloadFavorites(
                            context,
                            ref,
                            downloadableSongs,
                          )
                          : null,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(
                    kIsWeb
                        ? 'Downloads unavailable on web'
                        : 'Download liked songs',
                  ),
                ),
              );
            }
            final song = favorites[index - 1];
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

  Future<void> _downloadFavorites(
    BuildContext context,
    WidgetRef ref,
    List<Song> songs,
  ) async {
    final service = await ref.read(youtubeCacheServiceProvider.future);
    await service.queueDownloads(songs, sourceName: 'Liked songs');
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Caching ${songs.length} liked songs one by one'),
        behavior: SnackBarBehavior.floating,
      ),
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
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surfaceGlass.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.library_music_rounded,
                color: Theme.of(context).colorScheme.primary,
                size: 38,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
