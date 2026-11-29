import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/state/command_result.dart';
import '../../../../data/models/smart_playlist.dart';
import '../../../../data/models/song.dart';
import '../../../../data/repositories/playlist_playback_state_repository.dart';
import '../../../../features/audio/application/player_bloc.dart';
import '../../../../features/audio/application/player_event.dart';
import '../../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../../features/downloads/application/smart_downloads_event.dart';
import '../../../../features/library/application/library_bloc.dart';
import '../../../../features/library/application/library_event.dart';
import '../../../../features/library/application/library_state.dart';
import '../../../../features/playlists/application/playlists_bloc.dart';
import '../../../../features/playlists/application/playlists_event.dart';
import '../../../widgets/playlist_dialogs.dart';
import '../../../widgets/song_tile.dart';
import 'playlists_tab.dart';

const _miniPlayerBottomClearance = 120.0;

enum _FavoriteSongAction {
  unlike,
  playNext,
  addToQueue,
  addToPlaylist,
  download,
  redownload,
}

class FavoritesTab extends StatefulWidget {
  const FavoritesTab({super.key});

  @override
  State<FavoritesTab> createState() => _FavoritesTabState();
}

class _FavoritesTabState extends State<FavoritesTab> {
  SongSortMode _sortMode = SongSortMode.title;
  bool _bulkMode = false;
  final _selected = <String>{};

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LibraryBloc, LibraryState>(
      buildWhen:
          (previous, current) =>
              previous.favorites != current.favorites ||
              previous.favoritePlayback != current.favoritePlayback,
      builder: (context, library) {
        return library.favorites.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error:
              (error, _) =>
                  Center(child: Text('Failed to load favorites: $error')),
          data: (favorites) {
            if (favorites.isEmpty) {
              return const LibraryEmptyMessage(
                message: 'No favorite songs yet.',
              );
            }
            final sortedFavorites = sortSongs(favorites, _sortMode);
            final continueState = library.favoritePlayback.value;
            final downloadableSongs =
                sortedFavorites.where((song) => song.isYoutube).toList();
            final canDownload = downloadableSongs.isNotEmpty && !kIsWeb;
            return ListView.builder(
              padding: const EdgeInsets.only(bottom: _miniPlayerBottomClearance),
              itemCount: sortedFavorites.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _FavoritesHeader(
                    sortMode: _sortMode,
                    bulkMode: _bulkMode,
                    selectedCount: _selected.length,
                    continueState: continueState,
                    onSortChanged: (mode) => setState(() => _sortMode = mode),
                    onToggleBulk:
                        () => setState(() {
                          _bulkMode = !_bulkMode;
                          if (!_bulkMode) _selected.clear();
                        }),
                    onDownload:
                        canDownload
                            ? () => _downloadFavorites(
                              context,
                              _bulkMode && _selected.isNotEmpty
                                  ? sortedFavorites
                                      .where(
                                        (song) => _selected.contains(
                                          songIdentity(song),
                                        ),
                                      )
                                      .where((song) => song.isYoutube)
                                      .toList()
                                  : downloadableSongs,
                            )
                            : null,
                    onContinue:
                        continueState == null
                            ? null
                            : () => _continueFromFavorites(
                              continueState,
                              sortedFavorites,
                            ),
                    onPlaySelected: () => _playSelected(sortedFavorites),
                    onClearSelection: () => setState(_selected.clear),
                  );
                }
                final song = sortedFavorites[index - 1];
                final key = songIdentity(song);
                return SongTile(
                  song: song,
                  onTap:
                      _bulkMode
                          ? () => _toggleFavoriteSelection(key)
                          : () {
                            context.read<PlayerBloc>().add(
                              PlaySongRequested(
                                song,
                                sortedFavorites,
                                surfaceId: 'favorites',
                              ),
                            );
                          },
                  onLongPress:
                      () => setState(() {
                        _bulkMode = true;
                        _selected.add(key);
                      }),
                  trailing:
                      _bulkMode
                          ? Checkbox(
                            value: _selected.contains(key),
                            onChanged: (_) => _toggleFavoriteSelection(key),
                          )
                          : IconButton(
                            tooltip: 'Favorite actions',
                            icon: const Icon(Icons.more_vert_rounded),
                            onPressed:
                                () => _showFavoriteActions(context, song),
                          ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _toggleFavoriteSelection(String key) {
    setState(() {
      if (!_selected.add(key)) _selected.remove(key);
    });
  }

  void _playSelected(List<Song> favorites) {
    final songs =
        favorites
            .where((song) => _selected.contains(songIdentity(song)))
            .toList();
    if (songs.isEmpty) return;
    context.read<PlayerBloc>().add(PlaySongRequested(songs.first, songs));
  }

  void _continueFromFavorites(
    PlaylistPlaybackState playbackState,
    List<Song> favorites,
  ) {
    final index = favorites.indexWhere(
      (song) => songIdentity(song) == playbackState.songIdentity,
    );
    if (index == -1) return;
    context.read<PlayerBloc>().add(
      PlaySongRequested(favorites[index], favorites, surfaceId: 'favorites'),
    );
  }

  Future<void> _downloadFavorites(
    BuildContext context,
    List<Song> songs,
  ) async {
    final downloads = context.read<SmartDownloadsBloc>();
    await downloads.dispatch(
      DownloadSongsRequested(songs, sourceName: 'Liked songs'),
    );
    if (!context.mounted) return;
    _showSnack(
      ScaffoldMessenger.of(context),
      'Caching ${songs.length} liked songs one by one',
    );
  }

  Future<void> _showFavoriteActions(BuildContext context, Song song) async {
    final action = await showModalBottomSheet<_FavoriteSongAction>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder: (_) => FavoriteActionsSheet(song: song),
    );
    if (action == null || !context.mounted) return;
    await _handleFavoriteAction(context, action, song);
  }

  Future<void> _handleFavoriteAction(
    BuildContext context,
    _FavoriteSongAction action,
    Song song,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    switch (action) {
      case _FavoriteSongAction.unlike:
        await context.read<LibraryBloc>().dispatch(FavoriteToggled(song));
        _showSnack(messenger, 'Removed "${song.title}" from favorites.');
      case _FavoriteSongAction.playNext:
        await context.read<PlayerBloc>().dispatch(QueuePlayNextRequested(song));
        _showSnack(messenger, 'Will play "${song.title}" next.');
      case _FavoriteSongAction.addToQueue:
        await context.read<PlayerBloc>().dispatch(QueueAddRequested(song));
        _showSnack(messenger, 'Added "${song.title}" to queue.');
      case _FavoriteSongAction.addToPlaylist:
        await _addToPlaylist(context, song);
      case _FavoriteSongAction.download:
        await context.read<SmartDownloadsBloc>().dispatch(
          DownloadSongsRequested([song]),
        );
        _showSnack(messenger, 'Downloading "${song.title}".');
      case _FavoriteSongAction.redownload:
        await context.read<SmartDownloadsBloc>().dispatch(
          SongRedownloadRequested(song),
        );
        _showSnack(messenger, 'Redownloading "${song.title}".');
    }
  }

  Future<void> _addToPlaylist(BuildContext context, Song song) async {
    final messenger = ScaffoldMessenger.of(context);
    final playlistsBloc = context.read<PlaylistsBloc>();
    final playlists = playlistsBloc.state.userPlaylists;

    Future<int?> createAndSelect() async {
      final name = await showPlaylistNameDialog(
        context,
        title: 'Create Playlist',
        confirmLabel: 'Create',
      );
      final playlistName = (name ?? '').trim();
      if (playlistName.isEmpty || !context.mounted) return null;
      return playlistsBloc.dispatch(PlaylistCreated(playlistName));
    }

    final playlistId =
        playlists.isEmpty
            ? await createAndSelect()
            : await showPlaylistPickerSheet(
              context,
              playlists: playlists,
              onCreateAndSelect: createAndSelect,
              useRootNavigator: true,
            );
    if (playlistId == null || !context.mounted) return;

    await playlistsBloc.dispatch(PlaylistSongAdded(playlistId, song));
    _showSnack(messenger, 'Added "${song.title}" to playlist.');
  }

  void _showSnack(ScaffoldMessengerState messenger, String message) {
    messenger.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

class _FavoritesHeader extends StatelessWidget {
  const _FavoritesHeader({
    required this.sortMode,
    required this.bulkMode,
    required this.selectedCount,
    required this.continueState,
    required this.onSortChanged,
    required this.onToggleBulk,
    required this.onDownload,
    required this.onContinue,
    required this.onPlaySelected,
    required this.onClearSelection,
  });

  final SongSortMode sortMode;
  final bool bulkMode;
  final int selectedCount;
  final PlaylistPlaybackState? continueState;
  final ValueChanged<SongSortMode> onSortChanged;
  final VoidCallback onToggleBulk;
  final VoidCallback? onDownload;
  final VoidCallback? onContinue;
  final VoidCallback onPlaySelected;
  final VoidCallback onClearSelection;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FavoritesToolbar(
            sortMode: sortMode,
            bulkMode: bulkMode,
            selectedCount: selectedCount,
            continueState: continueState,
            onSortChanged: onSortChanged,
            onToggleBulk: onToggleBulk,
            onDownload: onDownload,
            onContinue: onContinue,
          ),
          if (bulkMode && selectedCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: onPlaySelected,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Play selected'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onClearSelection,
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Clear'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class FavoritesToolbar extends StatelessWidget {
  const FavoritesToolbar({
    super.key,
    required this.sortMode,
    required this.bulkMode,
    required this.selectedCount,
    required this.continueState,
    required this.onSortChanged,
    required this.onToggleBulk,
    required this.onDownload,
    required this.onContinue,
  });

  final SongSortMode sortMode;
  final bool bulkMode;
  final int selectedCount;
  final PlaylistPlaybackState? continueState;
  final ValueChanged<SongSortMode> onSortChanged;
  final VoidCallback onToggleBulk;
  final VoidCallback? onDownload;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Favorites', style: theme.textTheme.titleLarge),
              ),
              PopupMenuButton<SongSortMode>(
                tooltip: 'Sort favorites',
                onSelected: onSortChanged,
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
                child: Chip(
                  avatar: const Icon(Icons.sort_rounded, size: 18),
                  label: Text(sortMode.label),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (continueState != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history_rounded),
              title: Text(continueState!.title),
              subtitle: Text(continueState!.artist),
              trailing: FilledButton(
                onPressed: onContinue,
                child: const Text('Continue'),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: onToggleBulk,
                icon: Icon(
                  bulkMode
                      ? Icons.checklist_rtl_rounded
                      : Icons.library_add_check_rounded,
                ),
                label: Text(
                  bulkMode && selectedCount > 0
                      ? '$selectedCount selected'
                      : bulkMode
                      ? 'Done'
                      : 'Select',
                ),
              ),
              OutlinedButton.icon(
                onPressed: onDownload,
                icon: const Icon(Icons.download_rounded),
                label: const Text('Download'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FavoriteActionsSheet extends StatelessWidget {
  const FavoriteActionsSheet({super.key, required this.song});

  final Song song;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCached = song.cacheStatus == SongCacheStatus.cached;
    return SafeArea(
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
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const _FavoriteActionTile(
            icon: Icons.favorite_rounded,
            label: 'Unlike',
            action: _FavoriteSongAction.unlike,
          ),
          const _FavoriteActionTile(
            icon: Icons.skip_next_rounded,
            label: 'Play next',
            action: _FavoriteSongAction.playNext,
          ),
          const _FavoriteActionTile(
            icon: Icons.queue_music_rounded,
            label: 'Add to queue',
            action: _FavoriteSongAction.addToQueue,
          ),
          const _FavoriteActionTile(
            icon: Icons.playlist_add_rounded,
            label: 'Add to playlist',
            action: _FavoriteSongAction.addToPlaylist,
          ),
          if (song.isYoutube && !kIsWeb)
            _FavoriteActionTile(
              icon:
                  isCached
                      ? Icons.download_for_offline_rounded
                      : Icons.download_rounded,
              label: isCached ? 'Redownload' : 'Download',
              action:
                  isCached
                      ? _FavoriteSongAction.redownload
                      : _FavoriteSongAction.download,
            ),
        ],
      ),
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
