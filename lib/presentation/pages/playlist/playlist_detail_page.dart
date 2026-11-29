import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/command_result.dart';
import '../../../core/state/load_state.dart';
import '../../../data/local/database/song_entity.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../features/audio/application/player_bloc.dart';
import '../../../features/audio/application/player_event.dart';
import '../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../features/downloads/application/smart_downloads_event.dart';
import '../../../features/playlists/application/playlists_bloc.dart';
import '../../../features/playlists/application/playlists_event.dart';
import '../../../features/playlists/application/playlists_state.dart';
import '../../widgets/playlist_dialogs.dart';
import 'widgets/add_songs_sheet.dart';
import 'widgets/playlist_header.dart';
import 'widgets/playlist_search_and_empty.dart';
import 'widgets/playlist_song_tile.dart';

const _searchVisibilityThreshold = 12;
const _miniPlayerBottomClearance = 120.0;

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

  Future<void> _renamePlaylist(int playlistId, String currentName) async {
    final next = await showPlaylistNameDialog(
      context,
      title: 'Rename Playlist',
      confirmLabel: 'Save',
      initialValue: currentName,
    );
    final newName = (next ?? '').trim();
    if (newName.isEmpty || !mounted) return;
    await context.read<PlaylistsBloc>().dispatch(
      PlaylistRenamed(playlistId, newName),
    );
  }

  Future<void> _deletePlaylist(int playlistId) async {
    await context.read<PlaylistsBloc>().dispatch(PlaylistDeleted(playlistId));
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _openAddSongsSheet(int playlistId) async {
    if (!mounted) return;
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
            return AddSongsSheet(
              playlistId: playlistId,
              scrollController: scrollController,
            );
          },
        );
      },
    );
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

        return Scaffold(
          appBar: AppBar(
            title: const Text('Playlist'),
            actions: [
              if (!isSystem) ...[
                IconButton(
                  onPressed:
                      () => _renamePlaylist(
                        playlistId,
                        playlistAsync.value?.playlist.name ?? '',
                      ),
                  icon: const Icon(Icons.edit_rounded),
                ),
                IconButton(
                  onPressed: () => _deletePlaylist(playlistId),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ],
          ),
          floatingActionButton:
              isSystem
                  ? null
                  : FloatingActionButton.extended(
                    onPressed: () => _openAddSongsSheet(playlistId),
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
              final isSystemPlaylist = state.playlist.isSystem;
              _syncOptimisticSongs(playlistId, songs);
              final allEntities = _optimisticSongs ?? songs;
              final allSongModels =
                  allEntities.map((entity) => entity.toSong()).toList();
              final downloadableSongs =
                  allSongModels.where((song) => song.isYoutube).toList();
              final canDownload = downloadableSongs.isNotEmpty && !kIsWeb;

              final filter = _filterController.text.trim().toLowerCase();
              final isFiltering = filter.isNotEmpty;
              final visibleIndices = <int>[];
              for (var i = 0; i < allSongModels.length; i++) {
                final model = allSongModels[i];
                if (!isFiltering ||
                    model.title.toLowerCase().contains(filter) ||
                    model.artist.toLowerCase().contains(filter) ||
                    model.album.toLowerCase().contains(filter)) {
                  visibleIndices.add(i);
                }
              }

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: PlaylistHeader(
                      name: state.playlist.name,
                      songs: allSongModels,
                      downloadableSongs: downloadableSongs,
                      canDownload: canDownload,
                      onPlayAll:
                          allSongModels.isEmpty
                              ? null
                              : () => _playAll(allSongModels, shuffle: false),
                      onShuffle:
                          allSongModels.isEmpty
                              ? null
                              : () => _playAll(allSongModels, shuffle: true),
                      onDownload:
                          canDownload
                              ? () => _downloadPlaylist(
                                state.playlist.name,
                                downloadableSongs,
                              )
                              : null,
                    ),
                  ),
                  if (allEntities.length >= _searchVisibilityThreshold ||
                      isFiltering)
                    SliverToBoxAdapter(
                      child: PlaylistSearchField(
                        controller: _filterController,
                        resultCount: visibleIndices.length,
                        totalCount: allEntities.length,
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
                  _buildSongsSliver(
                    playlistId: playlistId,
                    isSystem: isSystemPlaylist,
                    isFiltering: isFiltering,
                    allEntities: allEntities,
                    allSongModels: allSongModels,
                    visibleIndices: visibleIndices,
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: _miniPlayerBottomClearance),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSongsSliver({
    required int playlistId,
    required bool isSystem,
    required bool isFiltering,
    required List<SongEntity> allEntities,
    required List<Song> allSongModels,
    required List<int> visibleIndices,
  }) {
    if (allEntities.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: PlaylistEmptyState.emptyPlaylist(isSystem: isSystem),
      );
    }
    if (visibleIndices.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: PlaylistEmptyState.noMatches(),
      );
    }
    final surfaceId = 'playlist:$playlistId';
    if (isSystem) {
      return SliverList.builder(
        itemCount: visibleIndices.length,
        itemBuilder: (context, idx) {
          final songIdx = visibleIndices[idx];
          return PlaylistSongTile(
            songEntity: allEntities[songIdx],
            song: allSongModels[songIdx],
            queue: allSongModels,
            surfaceId: surfaceId,
          );
        },
      );
    }
    if (isFiltering) {
      return SliverList.builder(
        itemCount: visibleIndices.length,
        itemBuilder: (context, idx) {
          final songIdx = visibleIndices[idx];
          final entity = allEntities[songIdx];
          return Dismissible(
            key: ValueKey('filtered-playlist-song-${entity.id}'),
            direction: DismissDirection.endToStart,
            background: const RemoveSongBackground(),
            onDismissed:
                (_) => _removeWithUndo(
                  playlistId: playlistId,
                  song: entity,
                  currentSongs: allEntities,
                ),
            child: PlaylistSongTile(
              songEntity: entity,
              song: allSongModels[songIdx],
              queue: allSongModels,
              surfaceId: surfaceId,
            ),
          );
        },
      );
    }
    return SliverReorderableList(
      itemCount: allEntities.length,
      onReorderItem:
          (oldIndex, newIndex) => _reorderOptimistically(
            playlistId: playlistId,
            oldIndex: oldIndex,
            newIndex: newIndex,
            currentSongs: allEntities,
          ),
      itemBuilder: (context, index) {
        final entity = allEntities[index];
        return Dismissible(
          key: ValueKey('playlist-song-${entity.id}'),
          direction: DismissDirection.endToStart,
          background: const RemoveSongBackground(),
          onDismissed:
              (_) => _removeWithUndo(
                playlistId: playlistId,
                song: entity,
                currentSongs: allEntities,
              ),
          child: ReorderableDragStartListener(
            key: ValueKey('song-${entity.id}'),
            index: index,
            child: PlaylistSongTile(
              songEntity: entity,
              song: allSongModels[index],
              queue: allSongModels,
              surfaceId: surfaceId,
              showDragHandle: true,
            ),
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

  void _playAll(List<Song> songs, {required bool shuffle}) {
    if (songs.isEmpty) return;
    final queue = [...songs];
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
