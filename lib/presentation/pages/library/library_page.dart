import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/discovery.dart';
import '../../../data/models/playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/mixtape_feedback_repository.dart';
import '../../../data/repositories/playlist_repository.dart';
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

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showRefresh = _tabController.index == 2;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          if (showRefresh)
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
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Favorites'),
            Tab(text: 'Playlists'),
            Tab(text: 'Mixtape'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [_FavoritesTab(), _PlaylistsTab(), _MixtapeTab()],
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
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    DiscoveryMode.values.map((mode) {
                      final isSelected = selectedMode == mode;
                      final label = switch (mode) {
                        DiscoveryMode.mixtape => 'Mixtape',
                        DiscoveryMode.freshFinds => 'Fresh Finds',
                        DiscoveryMode.deepCuts => 'Deep Cuts',
                        DiscoveryMode.sameVibe => 'Same Vibe',
                        DiscoveryMode.trackRadio => 'Track Radio',
                      };
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: isSelected,
                          onSelected: (selected) {
                            if (selected) {
                              ref
                                  .read(discoveryDashboardProvider.notifier)
                                  .refresh(mode: mode);
                            }
                          },
                        ),
                      );
                    }).toList(),
              ),
            ),
            const SizedBox(height: 16),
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

enum _FavoriteSongAction {
  unlike,
  playNext,
  addToQueue,
  addToPlaylist,
  download,
  redownload,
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
              onLongPress: () => _showFavoriteActions(context, ref, song),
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

  Future<void> _showFavoriteActions(
    BuildContext context,
    WidgetRef ref,
    Song song,
  ) async {
    final action = await showModalBottomSheet<_FavoriteSongAction>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder:
          (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Text(
                    song.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _FavoriteActionTile(
                  icon: Icons.favorite_rounded,
                  label: 'Unlike',
                  action: _FavoriteSongAction.unlike,
                ),
                _FavoriteActionTile(
                  icon: Icons.skip_next_rounded,
                  label: 'Play next',
                  action: _FavoriteSongAction.playNext,
                ),
                _FavoriteActionTile(
                  icon: Icons.queue_music_rounded,
                  label: 'Add to queue',
                  action: _FavoriteSongAction.addToQueue,
                ),
                _FavoriteActionTile(
                  icon: Icons.playlist_add_rounded,
                  label: 'Add to playlist',
                  action: _FavoriteSongAction.addToPlaylist,
                ),
                if (song.isYoutube && !kIsWeb)
                  _FavoriteActionTile(
                    icon:
                        song.cacheStatus == SongCacheStatus.cached
                            ? Icons.download_for_offline_rounded
                            : Icons.download_rounded,
                    label:
                        song.cacheStatus == SongCacheStatus.cached
                            ? 'Redownload'
                            : 'Download',
                    action:
                        song.cacheStatus == SongCacheStatus.cached
                            ? _FavoriteSongAction.redownload
                            : _FavoriteSongAction.download,
                  ),
              ],
            ),
          ),
    );
    if (action == null || !context.mounted) return;
    await _handleFavoriteAction(context, ref, action, song);
  }

  Future<void> _handleFavoriteAction(
    BuildContext context,
    WidgetRef ref,
    _FavoriteSongAction action,
    Song song,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    switch (action) {
      case _FavoriteSongAction.unlike:
        await ref.read(songSyncProvider.notifier).toggleFavorite(song);
        _showSnack(messenger, 'Removed "${song.title}" from favorites.');
      case _FavoriteSongAction.playNext:
        final manager = await ref.read(audioQueueManagerProvider.future);
        await manager.playNext(song);
        _showSnack(messenger, 'Will play "${song.title}" next.');
      case _FavoriteSongAction.addToQueue:
        final manager = await ref.read(audioQueueManagerProvider.future);
        await manager.addToQueue(song);
        _showSnack(messenger, 'Added "${song.title}" to queue.');
      case _FavoriteSongAction.addToPlaylist:
        await _addToPlaylist(context, ref, song);
      case _FavoriteSongAction.download:
        final service = await ref.read(youtubeCacheServiceProvider.future);
        await service.queueDownload(song);
        _showSnack(messenger, 'Downloading "${song.title}".');
      case _FavoriteSongAction.redownload:
        final service = await ref.read(youtubeCacheServiceProvider.future);
        await service.removeCachedSong(song);
        await service.queueDownload(song);
        _showSnack(messenger, 'Redownloading "${song.title}".');
    }
  }

  Future<void> _addToPlaylist(
    BuildContext context,
    WidgetRef ref,
    Song song,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(playlistRepositoryProvider);
    final playlists =
        (await repository.getAll())
            .where((playlist) => !playlist.isSystem)
            .toList();
    if (!context.mounted) return;

    int? playlistId;
    if (playlists.isEmpty) {
      playlistId = await _createPlaylist(context, ref);
    } else {
      playlistId = await _selectPlaylist(context, ref, playlists);
    }
    if (playlistId == null) return;

    await ref
        .read(playlistMutationsProvider.notifier)
        .addSongModel(playlistId, song);
    _showSnack(messenger, 'Added "${song.title}" to playlist.');
  }

  Future<int?> _selectPlaylist(
    BuildContext context,
    WidgetRef ref,
    List<Playlist> playlists,
  ) {
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder:
          (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: Text(
                    'Add to playlist',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ...playlists.map(
                  (playlist) => ListTile(
                    leading: const Icon(Icons.queue_music_rounded),
                    title: Text(playlist.name),
                    subtitle: Text('${playlist.songIds.length} songs'),
                    onTap: () => Navigator.of(context).pop(playlist.id),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.playlist_add_rounded),
                  title: const Text('Create playlist'),
                  onTap: () async {
                    final id = await _createPlaylist(context, ref);
                    if (context.mounted) Navigator.of(context).pop(id);
                  },
                ),
              ],
            ),
          ),
    );
  }

  Future<int?> _createPlaylist(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    try {
      final name = await showDialog<String>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Create Playlist'),
              content: TextField(
                controller: controller,
                decoration: const InputDecoration(hintText: 'Playlist name'),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed:
                      () => Navigator.of(context).pop(controller.text.trim()),
                  child: const Text('Create'),
                ),
              ],
            ),
      );
      final playlistName = (name ?? '').trim();
      if (playlistName.isEmpty) return null;
      return ref.read(playlistRepositoryProvider).create(playlistName);
    } finally {
      controller.dispose();
    }
  }

  void _showSnack(ScaffoldMessengerState messenger, String message) {
    messenger.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

class _FavoriteActionTile extends StatelessWidget {
  const _FavoriteActionTile({
    required this.icon,
    required this.label,
    required this.action,
  });

  final IconData icon;
  final String label;
  final _FavoriteSongAction action;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: () => Navigator.of(context).pop(action),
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
