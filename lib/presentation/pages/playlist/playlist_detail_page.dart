import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/local/database/song_entity.dart';
import '../../../data/models/song.dart';
import '../../../providers/now_playing_provider.dart';
import '../../../providers/playlist_provider.dart';
import '../../../providers/song_provider.dart';
import '../../../providers/search_provider.dart';
import '../../../services/cache/youtube_cache_service.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_tile.dart';

class PlaylistDetailPage extends ConsumerWidget {
  const PlaylistDetailPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistId = int.tryParse(id);
    if (playlistId == null) {
      return const Scaffold(body: Center(child: Text('Invalid playlist id')));
    }

    final playlistAsync = ref.watch(playlistByIdProvider(playlistId));
    final isSystem = playlistAsync.value?.playlist.isSystem ?? false;
    final downloadableSongs =
        playlistAsync.value?.songs
            .map((song) => song.toSong())
            .where((song) => song.isYoutube)
            .toList() ??
        const <Song>[];
    final canDownload = downloadableSongs.isNotEmpty && !kIsWeb;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Playlist'),
        actions: [
          PopupMenuButton<_PlaylistDownloadAction>(
            enabled: downloadableSongs.isNotEmpty,
            tooltip: 'Playlist downloads',
            icon: const Icon(Icons.download_rounded),
            onSelected:
                canDownload
                    ? (action) => _handleDownloadAction(
                      context,
                      ref,
                      action,
                      playlistAsync.value?.playlist.name ?? 'Playlist',
                      downloadableSongs,
                    )
                    : null,
            itemBuilder:
                (context) => [
                  PopupMenuItem(
                    value: _PlaylistDownloadAction.download,
                    enabled: canDownload,
                    child: Text(
                      kIsWeb
                          ? 'Downloads unavailable on web'
                          : 'Download playlist',
                    ),
                  ),
                  PopupMenuItem(
                    value: _PlaylistDownloadAction.remove,
                    enabled: canDownload,
                    child: const Text('Remove playlist downloads'),
                  ),
                ],
          ),
          if (!isSystem) ...[
            IconButton(
              onPressed: () async {
                final current = playlistAsync.value?.playlist.name ?? '';
                final controller = TextEditingController(text: current);
                final next = await showDialog<String>(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        title: const Text('Rename Playlist'),
                        content: TextField(controller: controller),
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
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                );

                final newName = (next ?? '').trim();
                if (newName.isEmpty) return;
                await ref
                    .read(playlistMutationsProvider.notifier)
                    .rename(playlistId, newName);
                ref.invalidate(playlistByIdProvider(playlistId));
              },
              icon: const Icon(Icons.edit_rounded),
            ),
            IconButton(
              onPressed: () async {
                await ref
                    .read(playlistMutationsProvider.notifier)
                    .delete(playlistId);
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ],
      ),
      floatingActionButton:
          isSystem
              ? null
              : FloatingActionButton.extended(
                onPressed: () async {
                  if (!context.mounted) return;
                  await showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (context) {
                      return DraggableScrollableSheet(
                        expand: false,
                        initialChildSize: 0.75,
                        minChildSize: 0.4,
                        maxChildSize: 0.95,
                        builder: (context, scrollController) {
                          return _AddSongsSheet(
                            playlistId: playlistId,
                            scrollController: scrollController,
                          );
                        },
                      );
                    },
                  );
                  ref.invalidate(playlistByIdProvider(playlistId));
                },
                icon: const Icon(Icons.playlist_add_rounded),
                label: const Text('Add Songs'),
              ),
      body: playlistAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:
            (error, _) =>
                Center(child: Text('Failed to load playlist: $error')),
        data: (state) {
          if (state == null) {
            return const Center(child: Text('Playlist not found'));
          }

          final songs = [...state.songs];
          final isSystem = state.playlist.isSystem;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.playlist.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Text('${songs.length} songs'),
                  ],
                ),
              ),
              if (songs.isEmpty)
                const Expanded(
                  child: Center(
                    child: Text(
                      'No songs yet. Tap "Add Songs" to get started.',
                    ),
                  ),
                )
              else
                Expanded(
                  child:
                      isSystem
                          ? ListView.builder(
                            itemCount: songs.length,
                            itemBuilder: (context, index) {
                              final song = songs[index];
                              return _PlaylistSongTile(
                                song: song,
                                songs: songs,
                              );
                            },
                          )
                          : ReorderableListView.builder(
                            itemCount: songs.length,
                            onReorder: (oldIndex, newIndex) async {
                              final mutable = [...songs];
                              if (newIndex > oldIndex) newIndex -= 1;
                              final item = mutable.removeAt(oldIndex);
                              mutable.insert(newIndex, item);

                              await ref
                                  .read(playlistMutationsProvider.notifier)
                                  .reorderSongs(
                                    playlistId,
                                    mutable.map((e) => e.id).toList(),
                                  );
                              ref.invalidate(playlistByIdProvider(playlistId));
                            },
                            itemBuilder: (context, index) {
                              final song = songs[index];
                              return Dismissible(
                                key: ValueKey(song.id),
                                direction: DismissDirection.endToStart,
                                background: const ColoredBox(
                                  color: AppColors.raspberry,
                                ),
                                onDismissed: (_) async {
                                  await ref
                                      .read(playlistMutationsProvider.notifier)
                                      .removeSong(playlistId, song.id);
                                  ref.invalidate(
                                    playlistByIdProvider(playlistId),
                                  );
                                },
                                child: _PlaylistSongTile(
                                  key: ValueKey('song-${song.id}'),
                                  song: song,
                                  songs: songs,
                                ),
                              );
                            },
                          ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _handleDownloadAction(
    BuildContext context,
    WidgetRef ref,
    _PlaylistDownloadAction action,
    String playlistName,
    List<Song> songs,
  ) async {
    final service = await ref.read(youtubeCacheServiceProvider.future);
    switch (action) {
      case _PlaylistDownloadAction.download:
        await service.queueDownloads(songs, sourceName: playlistName);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Queued ${songs.length} playlist songs'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      case _PlaylistDownloadAction.remove:
        for (final song in songs) {
          await service.removeCachedSong(song);
        }
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Removed playlist downloads'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }
}

enum _PlaylistDownloadAction { download, remove }

class _PlaylistSongTile extends ConsumerWidget {
  const _PlaylistSongTile({super.key, required this.song, required this.songs});

  final SongEntity song;
  final List<SongEntity> songs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SongTile(
      song: song.toSong(),
      onTap: () {
        final queue = songs.map((e) => e.toSong()).toList();
        ref.read(nowPlayingProvider.notifier).playSong(song.toSong(), queue);
      },
    );
  }
}

// ─── Add Songs Bottom Sheet ─────────────────────────────────────────────

class _AddSongsSheet extends ConsumerStatefulWidget {
  const _AddSongsSheet({
    required this.playlistId,
    required this.scrollController,
  });

  final int playlistId;
  final ScrollController scrollController;

  @override
  ConsumerState<_AddSongsSheet> createState() => _AddSongsSheetState();
}

class _AddSongsSheetState extends ConsumerState<_AddSongsSheet> {
  final _searchController = TextEditingController();
  final _addedIds = <String>{}; // Track songs added this session for feedback

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchProvider(SearchScope.playlistAdd));
    final localSongsAsync = ref.watch(localSongsProvider);

    return Column(
      children: [
        // ── Handle ──
        Center(
          child: Container(
            width: 42,
            height: 4,
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.3),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(
            'Add Songs',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        // ── Search bar ──
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
              ref
                  .read(searchProvider(SearchScope.playlistAdd).notifier)
                  .search(value);
            },
            decoration: InputDecoration(
              hintText: 'Search local library + YouTube',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                onPressed: () {
                  _searchController.clear();
                  ref
                      .read(searchProvider(SearchScope.playlistAdd).notifier)
                      .search('');
                },
                icon: const Icon(Icons.close_rounded),
              ),
              isDense: true,
            ),
          ),
        ),
        // ── Results ──
        Expanded(child: _buildResults(context, searchState, localSongsAsync)),
      ],
    );
  }

  Widget _buildResults(
    BuildContext context,
    AsyncValue<SearchResults> searchState,
    AsyncValue<List<Song>> localSongsAsync,
  ) {
    final hasQuery = _searchController.text.trim().isNotEmpty;

    if (!hasQuery) {
      // Show all local songs when no search is active
      return localSongsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (songs) {
          if (songs.isEmpty) {
            return const Center(
              child: Text('No local songs. Sync your library first.'),
            );
          }
          return ListView.builder(
            controller: widget.scrollController,
            itemCount: songs.length,
            itemBuilder: (context, index) => _buildSongItem(songs[index]),
          );
        },
      );
    }

    // Search mode
    return searchState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Search failed: $e')),
      data: (results) {
        if (results.local.isEmpty && results.youtube.isEmpty) {
          return const Center(child: Text('No results found.'));
        }

        final allSongs = <_SectionItem>[];

        if (results.local.isNotEmpty) {
          allSongs.add(const _SectionItem.header('Local'));
          for (final song in results.local) {
            allSongs.add(_SectionItem.song(song));
          }
        }
        if (results.youtube.isNotEmpty) {
          allSongs.add(const _SectionItem.header('YouTube Music'));
          for (final song in results.youtube) {
            allSongs.add(_SectionItem.song(song));
          }
        }

        return ListView.builder(
          controller: widget.scrollController,
          itemCount: allSongs.length,
          itemBuilder: (context, index) {
            final item = allSongs[index];
            if (item.isHeader) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
                child: Text(
                  item.headerTitle!,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              );
            }
            return _buildSongItem(item.song!);
          },
        );
      },
    );
  }

  Widget _buildSongItem(Song song) {
    final isAdded = _addedIds.contains(song.id);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: _buildLeading(song),
      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${song.artist} • ${song.album}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing:
          isAdded
              ? const Icon(Icons.check_circle_rounded, color: Colors.green)
              : IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: () => _addSong(song),
              ),
    );
  }

  Widget _buildLeading(Song song) {
    return SongArtwork(imageUrl: song.thumbnailUrl, isYoutube: song.isYoutube);
  }

  Future<void> _addSong(Song song) async {
    await ref
        .read(playlistMutationsProvider.notifier)
        .addSongModel(widget.playlistId, song);

    if (mounted) {
      setState(() => _addedIds.add(song.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added "${song.title}"'),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

// ── Helper for mixed section list ───────────────────────────────────────

class _SectionItem {
  final bool isHeader;
  final String? headerTitle;
  final Song? song;

  const _SectionItem.header(this.headerTitle) : isHeader = true, song = null;
  const _SectionItem.song(this.song) : isHeader = false, headerTitle = null;
}
