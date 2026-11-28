import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/command_result.dart';
import '../../../core/state/load_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/local/database/song_entity.dart';
import '../../../data/models/smart_playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../features/audio/application/player_bloc.dart';
import '../../../features/audio/application/player_event.dart';
import '../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../features/downloads/application/smart_downloads_event.dart';
import '../../../features/downloads/application/smart_downloads_state.dart';
import '../../../features/library/application/library_bloc.dart';
import '../../../features/library/application/library_state.dart';
import '../../../features/playlists/application/playlists_bloc.dart';
import '../../../features/playlists/application/playlists_event.dart';
import '../../../features/playlists/application/playlists_state.dart';
import '../../../features/search/application/search_bloc.dart';
import '../../../features/search/application/search_event.dart';
import '../../../features/search/application/search_state.dart';
import '../../../services/cache/youtube_cache_service.dart';
import '../../widgets/song_artwork.dart';

class PlaylistDetailPage extends StatefulWidget {
  const PlaylistDetailPage({super.key, required this.id});
  final String id;

  @override
  State<PlaylistDetailPage> createState() => _PlaylistDetailPageState();
}

class _PlaylistDetailPageState extends State<PlaylistDetailPage> {
  final _filterController = TextEditingController();
  List<SongEntity>? _optimisticSongs;
  int? _syncedPlaylistId;
  int _pendingMutations = 0;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadPlaylist();
  }

  @override
  void didUpdateWidget(covariant PlaylistDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.id != oldWidget.id) _loadPlaylist();
  }

  void _loadPlaylist() {
    final id = int.tryParse(widget.id);
    if (id != null) {
      context.read<PlaylistsBloc>().add(PlaylistDetailsRequested(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final playlistId = int.tryParse(widget.id);
    if (playlistId == null) {
      return const Scaffold(body: Center(child: Text('Invalid playlist id')));
    }

    return BlocSelector<
      PlaylistsBloc,
      PlaylistsState,
      LoadState<PlaylistWithSongs?>
    >(
      selector: (state) => state.detail(playlistId),
      builder: (context, playlistAsync) {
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
                    if (newName.isEmpty || !context.mounted) return;
                    await context.read<PlaylistsBloc>().dispatch(
                      PlaylistRenamed(playlistId, newName),
                    );
                  },
                  icon: const Icon(Icons.edit_rounded),
                ),
                IconButton(
                  onPressed: () async {
                    await context.read<PlaylistsBloc>().dispatch(
                      PlaylistDeleted(playlistId),
                    );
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
              _syncOptimisticSongs(playlistId, songs);
              final allSongs = _optimisticSongs ?? songs;
              final filter = _filterController.text.trim().toLowerCase();
              final visibleSongs =
                  filter.isEmpty
                      ? allSongs
                      : allSongs.where((song) {
                        final model = song.toSong();
                        return model.title.toLowerCase().contains(filter) ||
                            model.artist.toLowerCase().contains(filter) ||
                            model.album.toLowerCase().contains(filter);
                      }).toList();
              final isFiltering = filter.isNotEmpty;

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _PlaylistHeader(
                      name: state.playlist.name,
                      songs: allSongs.map((song) => song.toSong()).toList(),
                      downloadableSongs: downloadableSongs,
                      canDownload: canDownload,
                      onPlayAll:
                          allSongs.isEmpty
                              ? null
                              : () => _playAll(allSongs, shuffle: false),
                      onShuffle:
                          allSongs.isEmpty
                              ? null
                              : () => _playAll(allSongs, shuffle: true),
                      onDownload:
                          canDownload
                              ? () => _downloadPlaylist(
                                state.playlist.name,
                                downloadableSongs,
                              )
                              : null,
                    ),
                  ),
                  if (allSongs.length >= 12 || isFiltering)
                    SliverToBoxAdapter(
                      child: _PlaylistSearchField(
                        controller: _filterController,
                        resultCount: visibleSongs.length,
                        totalCount: allSongs.length,
                        onChanged: (_) => setState(() {}),
                        onClear:
                            isFiltering
                                ? () {
                                  _filterController.clear();
                                  setState(() {});
                                }
                                : null,
                      ),
                    ),
                  if (allSongs.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyPlaylistState(isSystem: isSystem),
                    )
                  else if (visibleSongs.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyFilterState(),
                    )
                  else if (isSystem)
                    SliverList.builder(
                      itemCount: visibleSongs.length,
                      itemBuilder: (context, index) {
                        final song = visibleSongs[index];
                        return _PlaylistSongTile(
                          song: song,
                          songs: allSongs,
                          surfaceId: 'playlist:$playlistId',
                        );
                      },
                    )
                  else if (isFiltering)
                    SliverList.builder(
                      itemCount: visibleSongs.length,
                      itemBuilder: (context, index) {
                        final song = visibleSongs[index];
                        return Dismissible(
                          key: ValueKey('filtered-playlist-song-${song.id}'),
                          direction: DismissDirection.endToStart,
                          background: const _RemoveSongBackground(),
                          onDismissed:
                              (_) => _removeWithUndo(
                                playlistId: playlistId,
                                song: song,
                                currentSongs: allSongs,
                              ),
                          child: _PlaylistSongTile(
                            song: song,
                            songs: allSongs,
                            surfaceId: 'playlist:$playlistId',
                          ),
                        );
                      },
                    )
                  else
                    SliverReorderableList(
                      itemCount: allSongs.length,
                      onReorderItem:
                          (oldIndex, newIndex) => _reorderOptimistically(
                            playlistId: playlistId,
                            oldIndex: oldIndex,
                            newIndex: newIndex,
                            currentSongs: allSongs,
                          ),
                      itemBuilder: (context, index) {
                        final song = allSongs[index];
                        return Dismissible(
                          key: ValueKey('playlist-song-${song.id}'),
                          direction: DismissDirection.endToStart,
                          background: const _RemoveSongBackground(),
                          onDismissed:
                              (_) => _removeWithUndo(
                                playlistId: playlistId,
                                song: song,
                                currentSongs: allSongs,
                              ),
                          child: ReorderableDragStartListener(
                            key: ValueKey('song-${song.id}'),
                            index: index,
                            child: _PlaylistSongTile(
                              song: song,
                              songs: allSongs,
                              surfaceId: 'playlist:$playlistId',
                              showDragHandle: true,
                            ),
                          ),
                        );
                      },
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 120)),
                ],
              );
            },
          ),
        );
      },
    );
  }

  void _syncOptimisticSongs(int playlistId, List<SongEntity> songs) {
    if (_syncedPlaylistId != playlistId) {
      _syncedPlaylistId = playlistId;
      _optimisticSongs = [...songs];
      _pendingMutations = 0;
      return;
    }

    if (_pendingMutations == 0 && !_sameSongIds(_optimisticSongs, songs)) {
      _optimisticSongs = [...songs];
    }
  }

  bool _sameSongIds(List<SongEntity>? left, List<SongEntity> right) {
    if (left == null || left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i].id != right[i].id) return false;
    }
    return true;
  }

  Future<void> _reorderOptimistically({
    required int playlistId,
    required int oldIndex,
    required int newIndex,
    required List<SongEntity> currentSongs,
  }) async {
    final previous = [...currentSongs];
    final mutable = [...currentSongs];
    if (newIndex > oldIndex) newIndex -= 1;
    final item = mutable.removeAt(oldIndex);
    mutable.insert(newIndex, item);

    setState(() {
      _pendingMutations++;
      _optimisticSongs = mutable;
    });

    try {
      await context.read<PlaylistsBloc>().dispatch(
        PlaylistReordered(playlistId, mutable.map((e) => e.id).toList()),
      );
      if (!mounted) return;
      context.read<PlaylistsBloc>().add(PlaylistDetailsRequested(playlistId));
    } catch (_) {
      if (!mounted) return;
      setState(() => _optimisticSongs = previous);
      _showSnack(context, 'Could not reorder playlist.');
    } finally {
      if (mounted) {
        setState(_decrementPendingMutations);
      }
    }
  }

  Future<void> _removeWithUndo({
    required int playlistId,
    required SongEntity song,
    required List<SongEntity> currentSongs,
  }) async {
    final previous = [...currentSongs];
    final removeIndex = previous.indexWhere((item) => item.id == song.id);
    if (removeIndex == -1) return;
    final next = [...previous]..removeAt(removeIndex);

    setState(() {
      _pendingMutations++;
      _optimisticSongs = next;
    });

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final reason =
        await messenger
            .showSnackBar(
              SnackBar(
                content: Text('Removed "${song.title}".'),
                behavior: SnackBarBehavior.floating,
                action: SnackBarAction(label: 'Undo', onPressed: () {}),
              ),
            )
            .closed;

    if (!mounted) return;
    if (reason == SnackBarClosedReason.action) {
      setState(() {
        _decrementPendingMutations();
        _optimisticSongs = previous;
      });
      return;
    }

    try {
      await context.read<PlaylistsBloc>().dispatch(
        PlaylistSongRemoved(playlistId, song.id),
      );
      if (!mounted) return;
      context.read<PlaylistsBloc>().add(PlaylistDetailsRequested(playlistId));
    } catch (_) {
      if (!mounted) return;
      setState(() => _optimisticSongs = previous);
      _showSnack(context, 'Could not remove this song.');
    } finally {
      if (mounted) {
        setState(_decrementPendingMutations);
      }
    }
  }

  void _playAll(List<SongEntity> songs, {required bool shuffle}) {
    if (songs.isEmpty) return;
    final queue = songs.map((song) => song.toSong()).toList();
    if (shuffle) queue.shuffle();
    context.read<PlayerBloc>().add(PlaySongRequested(queue.first, queue));
  }

  Future<void> _downloadPlaylist(String playlistName, List<Song> songs) async {
    if (songs.isEmpty || kIsWeb) return;
    final downloads = context.read<SmartDownloadsBloc>();
    await downloads.dispatch(
      DownloadSongsRequested(songs, sourceName: playlistName),
    );
    if (!mounted) return;
    _showSnack(context, 'Queued ${songs.length} playlist songs.');
  }

  void _decrementPendingMutations() {
    if (_pendingMutations > 0) _pendingMutations--;
  }
}

void _showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
}

class _PlaylistHeader extends StatelessWidget {
  const _PlaylistHeader({
    required this.name,
    required this.songs,
    required this.downloadableSongs,
    required this.canDownload,
    required this.onPlayAll,
    required this.onShuffle,
    required this.onDownload,
  });

  final String name;
  final List<Song> songs;
  final List<Song> downloadableSongs;
  final bool canDownload;
  final VoidCallback? onPlayAll;
  final VoidCallback? onShuffle;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final youtubeCount = songs.where((song) => song.isYoutube).length;
    final localCount = songs.length - youtubeCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceGlass.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PlaylistCoverPreview(songs: songs),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w900),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _playlistSubtitle(
                            songs.length,
                            localCount,
                            youtubeCount,
                          ),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (canDownload) ...[
                const SizedBox(height: 14),
                _SyncToDeepCacheSwitch(
                  songs: downloadableSongs,
                  playlistName: name,
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onPlayAll,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Play all'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: onShuffle,
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('Shuffle'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onDownload,
                    icon: const Icon(Icons.download_rounded),
                    label: Text(kIsWeb ? 'Download unavailable' : 'Download'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _playlistSubtitle(int total, int local, int youtube) {
    if (total == 0) return 'No songs yet';
    final parts = [
      '$total ${total == 1 ? 'song' : 'songs'}',
      if (local > 0) '$local local',
      if (youtube > 0) '$youtube YouTube',
    ];
    return parts.join(' - ');
  }
}

class _PlaylistSearchField extends StatelessWidget {
  const _PlaylistSearchField({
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

class _EmptyFilterState extends StatelessWidget {
  const _EmptyFilterState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 44,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'No playlist matches',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const Text(
              'Try a different title, artist, or album.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistCoverPreview extends StatelessWidget {
  const _PlaylistCoverPreview({required this.songs});

  final List<Song> songs;

  @override
  Widget build(BuildContext context) {
    final previewSongs = songs.take(4).toList();
    return SizedBox.square(
      dimension: 84,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surfaceContainer.withValues(alpha: 0.7),
          ),
          child:
              previewSongs.isEmpty
                  ? const Icon(
                    Icons.queue_music_rounded,
                    color: AppColors.textMuted,
                    size: 34,
                  )
                  : GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                        ),
                    itemCount: previewSongs.length == 1 ? 1 : 4,
                    itemBuilder: (context, index) {
                      final song = previewSongs[index % previewSongs.length];
                      return SongArtwork(
                        imageUrl: song.thumbnailUrl,
                        isYoutube: song.isYoutube,
                        size: 42,
                      );
                    },
                  ),
        ),
      ),
    );
  }
}

class _EmptyPlaylistState extends StatelessWidget {
  const _EmptyPlaylistState({required this.isSystem});

  final bool isSystem;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.playlist_add_rounded,
              size: 44,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 14),
            Text(
              isSystem ? 'No songs found' : 'Build this playlist',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              isSystem
                  ? 'Songs will appear here when your library is available.'
                  : 'Tap Add Songs to search your library and YouTube Music.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoveSongBackground extends StatelessWidget {
  const _RemoveSongBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.only(right: 18),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        color: AppColors.raspberry.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
    );
  }
}

class _PlaylistSongTile extends StatelessWidget {
  const _PlaylistSongTile({
    required this.song,
    required this.songs,
    this.surfaceId,
    this.showDragHandle = false,
  });

  final SongEntity song;
  final List<SongEntity> songs;
  final String? surfaceId;
  final bool showDragHandle;

  @override
  Widget build(BuildContext context) {
    final songModel = song.toSong();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Material(
        color: AppColors.surfaceGlass.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _WaterFillingThumbnail(song: song, size: 48),
            title: Text(
              songModel.title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                songModel.artist,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            trailing:
                showDragHandle
                    ? const Icon(
                      Icons.drag_handle_rounded,
                      color: AppColors.textMuted,
                      size: 20,
                    )
                    : null,
            onTap: () {
              final queue = songs.map((e) => e.toSong()).toList();
              context.read<PlayerBloc>().add(
                PlaySongRequested(songModel, queue, surfaceId: surfaceId),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WaterFillingThumbnail extends StatelessWidget {
  const _WaterFillingThumbnail({required this.song, required this.size});

  final SongEntity song;
  final double size;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      SmartDownloadsBloc,
      SmartDownloadsState,
      YoutubeDownloadState?
    >(
      selector: (state) => state.progress.value,
      builder: (context, downloadState) {
        final isDownloadingThis =
            downloadState != null &&
            downloadState.isActive &&
            downloadState.activeTitle == song.title;

        double fillRatio = 0.0;
        bool isQueued = false;
        bool isCached = false;

        if (song.cacheStatus == SongCacheStatus.cached) {
          fillRatio = 1.0;
          isCached = true;
        } else if (song.cacheStatus == SongCacheStatus.downloading) {
          fillRatio = isDownloadingThis ? downloadState.activeProgress : 0.15;
        } else if (song.cacheStatus == SongCacheStatus.queued) {
          fillRatio = 0.05;
          isQueued = true;
        }

        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  (isDownloadingThis || isQueued)
                      ? const Color(0xFF00FFCC).withValues(alpha: 0.5)
                      : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Stack(
              children: [
                Positioned.fill(
                  child: SongArtwork(
                    imageUrl: song.thumbnailUrl,
                    isYoutube: song.isYoutube,
                    size: size,
                  ),
                ),
                if (fillRatio > 0)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: size * fillRatio,
                    child: Container(
                      color: const Color(0xFF00BFFF).withValues(alpha: 0.36),
                      child:
                          isDownloadingThis
                              ? const LinearProgressIndicator(
                                minHeight: 1.5,
                                backgroundColor: Colors.transparent,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF00FFCC),
                                ),
                              )
                              : null,
                    ),
                  ),
                if (isCached)
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.elasticOut,
                      builder: (context, scale, child) {
                        return Transform.scale(scale: scale, child: child);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Color(0xFF00FFCC),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          size: 8,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                if (isQueued)
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: const Icon(
                      Icons.hourglass_bottom_rounded,
                      size: 10,
                      color: Color(0xFF00BFFF),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SyncToDeepCacheSwitch extends StatelessWidget {
  const _SyncToDeepCacheSwitch({
    required this.songs,
    required this.playlistName,
  });

  final List<Song> songs;
  final String playlistName;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      SmartDownloadsBloc,
      SmartDownloadsState,
      YoutubeDownloadState?
    >(
      selector: (state) => state.progress.value,
      builder: (context, downloadState) {
        final isSyncing =
            downloadState != null &&
            downloadState.isActive &&
            downloadState.sourceName == playlistName;

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Sync Offline',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              value: isSyncing,
              activeTrackColor: const Color(0xFF00FFCC).withValues(alpha: 0.5),
              activeThumbColor: const Color(0xFF00FFCC),
              onChanged: (active) async {
                final messenger = ScaffoldMessenger.of(context);
                final theme = Theme.of(context);
                final downloads = context.read<SmartDownloadsBloc>();
                if (active) {
                  await downloads.dispatch(
                    DownloadSongsRequested(songs, sourceName: playlistName),
                  );
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('Offline sync queued for "$playlistName".'),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: theme.colorScheme.primary,
                    ),
                  );
                } else {
                  for (final song in songs) {
                    await downloads.dispatch(CachedSongRemovalRequested(song));
                  }
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Removed playlist offline sync cache.'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }
}

// ─── Add Songs Bottom Sheet ─────────────────────────────────────────────

class _AddSongsSheet extends StatefulWidget {
  const _AddSongsSheet({
    required this.playlistId,
    required this.scrollController,
  });

  final int playlistId;
  final ScrollController scrollController;

  @override
  State<_AddSongsSheet> createState() => _AddSongsSheetState();
}

class _AddSongsSheetState extends State<_AddSongsSheet> {
  final _searchController = TextEditingController();
  final _addedIds = <String>{}; // Track songs added this session for feedback

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<SearchBloc, SearchState, LoadState<SearchResults>>(
      selector: (state) => state.playlistAdd,
      builder: (context, searchState) {
        return BlocSelector<LibraryBloc, LibraryState, LoadState<List<Song>>>(
          selector: (state) => state.songs,
          builder: (context, localSongsAsync) {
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
                      context.read<SearchBloc>().add(
                        SearchRequested(SearchScope.playlistAdd, value),
                      );
                    },
                    decoration: InputDecoration(
                      hintText: 'Search local library + YouTube',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: IconButton(
                        onPressed: () {
                          _searchController.clear();
                          context.read<SearchBloc>().add(
                            SearchRequested(SearchScope.playlistAdd, ''),
                          );
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                      isDense: true,
                    ),
                  ),
                ),
                // ── Results ──
                Expanded(
                  child: _buildResults(context, searchState, localSongsAsync),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildResults(
    BuildContext context,
    LoadState<SearchResults> searchState,
    LoadState<List<Song>> localSongsAsync,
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
    final identity = songIdentity(song);
    final isAdded = _addedIds.contains(identity);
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
    final identity = songIdentity(song);
    final playlist = await context.read<PlaylistRepository>().getById(
      widget.playlistId,
    );
    final hasDuplicate =
        playlist?.songs
            .map((entity) => songIdentity(entity.toSong()))
            .contains(identity) ??
        false;
    var allowDuplicate = false;
    if (hasDuplicate && mounted) {
      final action = await showDialog<_DuplicateSongAction>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Song already in playlist'),
              content: Text(
                '"${song.title}" looks like it is already in this playlist.',
              ),
              actions: [
                TextButton(
                  onPressed:
                      () =>
                          Navigator.of(context).pop(_DuplicateSongAction.skip),
                  child: const Text('Skip duplicate'),
                ),
                FilledButton(
                  onPressed:
                      () => Navigator.of(
                        context,
                      ).pop(_DuplicateSongAction.addAnyway),
                  child: const Text('Add anyway'),
                ),
              ],
            ),
      );
      if (action != _DuplicateSongAction.addAnyway) return;
      allowDuplicate = true;
    }

    if (!mounted) return;
    await context.read<PlaylistsBloc>().dispatch(
      PlaylistSongAdded(
        widget.playlistId,
        song,
        allowDuplicate: allowDuplicate,
      ),
    );

    if (mounted) {
      setState(() => _addedIds.add(identity));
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

enum _DuplicateSongAction { skip, addAnyway }
