import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/command_result.dart';
import '../../../core/state/load_state.dart';
import '../../../data/models/smart_playlist.dart';
import '../../../data/models/song.dart';
import '../../../features/audio/application/player_bloc.dart';
import '../../../features/audio/application/player_event.dart';
import '../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../features/downloads/application/smart_downloads_event.dart';
import '../../../features/library/application/library_bloc.dart';
import '../../../features/library/application/library_state.dart';
import '../../widgets/song_tile.dart';

class SmartPlaylistDetailPage extends StatefulWidget {
  const SmartPlaylistDetailPage({super.key, required this.type});

  final SmartPlaylistType type;

  @override
  State<SmartPlaylistDetailPage> createState() =>
      _SmartPlaylistDetailPageState();
}

class _SmartPlaylistDetailPageState extends State<SmartPlaylistDetailPage> {
  SongSortMode _sortMode = SongSortMode.title;
  final _selected = <String>{};
  bool _bulkMode = false;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<LibraryBloc, LibraryState, LoadState<SmartPlaylist>>(
      selector: (state) => state.smartPlaylist(widget.type),
      builder: (context, playlistAsync) {
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.type.title),
            actions: [
              IconButton(
                tooltip: _bulkMode ? 'Done' : 'Bulk edit',
                onPressed: () {
                  setState(() {
                    _bulkMode = !_bulkMode;
                    if (!_bulkMode) _selected.clear();
                  });
                },
                icon: Icon(
                  _bulkMode ? Icons.check_rounded : Icons.checklist_rounded,
                ),
              ),
              PopupMenuButton<SongSortMode>(
                tooltip: 'Sort songs',
                onSelected: (mode) => setState(() => _sortMode = mode),
                itemBuilder:
                    (context) =>
                        SongSortMode.values
                            .map(
                              (mode) => PopupMenuItem(
                                value: mode,
                                child: Text(mode.label),
                              ),
                            )
                            .toList(),
              ),
            ],
          ),
          bottomNavigationBar:
              _bulkMode && _selected.isNotEmpty
                  ? _BulkBar(
                    selectedCount: _selected.length,
                    onDownload: () => _downloadSelected(playlistAsync.value),
                    onPlayNext: () => _playSelectedNext(playlistAsync.value),
                    onClear: () => setState(_selected.clear),
                  )
                  : null,
          body: playlistAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error:
                (error, _) => Center(
                  child: Text('Failed to load smart playlist: $error'),
                ),
            data: (playlist) {
              final songs = sortSongs(playlist.songs, _sortMode);
              if (songs.isEmpty) {
                return _EmptySmartPlaylist(type: widget.type);
              }

              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 120),
                itemCount: songs.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _SmartHeader(
                      playlist: playlist,
                      songs: songs,
                      onPlayAll: () => _playAll(songs),
                      onShuffle: () => _playAll(songs, shuffle: true),
                    );
                  }
                  final song = songs[index - 1];
                  final key = songIdentity(song);
                  return SongTile(
                    song: song,
                    onTap:
                        _bulkMode
                            ? () => _toggleSelected(key)
                            : () => _playFromSmartPlaylist(song, songs),
                    onLongPress: () {
                      setState(() {
                        _bulkMode = true;
                        _selected.add(key);
                      });
                    },
                    trailing:
                        _bulkMode
                            ? Checkbox(
                              value: _selected.contains(key),
                              onChanged: (_) => _toggleSelected(key),
                            )
                            : null,
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  void _toggleSelected(String key) {
    setState(() {
      if (!_selected.add(key)) _selected.remove(key);
    });
  }

  void _playAll(List<Song> songs, {bool shuffle = false}) {
    if (songs.isEmpty) return;
    final queue = [...songs];
    if (shuffle) queue.shuffle();
    _playFromSmartPlaylist(queue.first, queue);
  }

  Future<void> _playFromSmartPlaylist(Song song, List<Song> queue) async {
    await context.read<PlayerBloc>().dispatch(
      PlaySongRequested(song, queue, surfaceId: 'smart:${widget.type.id}'),
    );
  }

  Future<void> _downloadSelected(SmartPlaylist? playlist) async {
    if (playlist == null || kIsWeb) return;
    final songs =
        playlist.songs
            .where((song) => _selected.contains(songIdentity(song)))
            .where((song) => song.isYoutube)
            .toList();
    if (songs.isEmpty) return;
    final downloads = context.read<SmartDownloadsBloc>();
    await downloads.dispatch(
      DownloadSongsRequested(songs, sourceName: widget.type.title),
    );
  }

  Future<void> _playSelectedNext(SmartPlaylist? playlist) async {
    if (playlist == null) return;
    final songs =
        playlist.songs
            .where((song) => _selected.contains(songIdentity(song)))
            .toList();
    if (songs.isEmpty) return;
    await context.read<PlayerBloc>().dispatch(
      PlaySongRequested(songs.first, songs),
    );
  }
}

class _SmartHeader extends StatelessWidget {
  const _SmartHeader({
    required this.playlist,
    required this.songs,
    required this.onPlayAll,
    required this.onShuffle,
  });

  final SmartPlaylist playlist;
  final List<Song> songs;
  final VoidCallback onPlayAll;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(playlist.description),
          const SizedBox(height: 10),
          Text('${songs.length} ${songs.length == 1 ? 'song' : 'songs'}'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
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
            ],
          ),
        ],
      ),
    );
  }
}

class _BulkBar extends StatelessWidget {
  const _BulkBar({
    required this.selectedCount,
    required this.onDownload,
    required this.onPlayNext,
    required this.onClear,
  });

  final int selectedCount;
  final VoidCallback onDownload;
  final VoidCallback onPlayNext;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Expanded(child: Text('$selectedCount selected')),
            IconButton(
              tooltip: 'Play selected',
              onPressed: onPlayNext,
              icon: const Icon(Icons.play_arrow_rounded),
            ),
            IconButton(
              tooltip: 'Download selected',
              onPressed: onDownload,
              icon: const Icon(Icons.download_rounded),
            ),
            IconButton(
              tooltip: 'Clear selection',
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySmartPlaylist extends StatelessWidget {
  const _EmptySmartPlaylist({required this.type});

  final SmartPlaylistType type;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '${type.title} is empty for now.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
