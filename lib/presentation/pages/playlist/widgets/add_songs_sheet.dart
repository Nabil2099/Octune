import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/state/command_result.dart';
import '../../../../core/state/load_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/smart_playlist.dart';
import '../../../../data/models/song.dart';
import '../../../../features/library/application/library_bloc.dart';
import '../../../../features/library/application/library_state.dart';
import '../../../../features/playlists/application/playlists_bloc.dart';
import '../../../../features/playlists/application/playlists_event.dart';
import '../../../../features/search/application/search_bloc.dart';
import '../../../../features/search/application/search_event.dart';
import '../../../../features/search/application/search_state.dart';
import '../../../widgets/song_artwork.dart';

enum _DuplicateSongAction { skip, addAnyway }

class AddSongsSheet extends StatefulWidget {
  const AddSongsSheet({
    super.key,
    required this.playlistId,
    required this.scrollController,
  });

  final int playlistId;
  final ScrollController scrollController;

  @override
  State<AddSongsSheet> createState() => _AddSongsSheetState();
}

class _AddSongsSheetState extends State<AddSongsSheet> {
  final _searchController = TextEditingController();
  final _addedIds = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocSelector<SearchBloc, SearchState, LoadState<SearchResults>>(
      selector: (state) => state.playlistAdd,
      builder: (context, searchState) {
        return BlocSelector<LibraryBloc, LibraryState, LoadState<List<Song>>>(
          selector: (state) => state.songs,
          builder: (context, localSongsAsync) {
            return Column(
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Text('Add Songs', style: theme.textTheme.titleMedium),
                ),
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
                Expanded(
                  child: _AddSongsResultsList(
                    hasQuery: _searchController.text.trim().isNotEmpty,
                    searchState: searchState,
                    localSongsAsync: localSongsAsync,
                    scrollController: widget.scrollController,
                    addedIds: _addedIds,
                    onAddSong: _addSong,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _addSong(Song song) async {
    final playlistsBloc = context.read<PlaylistsBloc>();
    final identity = songIdentity(song);
    final hasDuplicate = playlistsBloc.state.containsSong(
      widget.playlistId,
      song,
    );
    var allowDuplicate = false;

    if (hasDuplicate && mounted) {
      final action = await showDialog<_DuplicateSongAction>(
        context: context,
        builder: (_) => _DuplicateSongDialog(songTitle: song.title),
      );
      if (action != _DuplicateSongAction.addAnyway) return;
      allowDuplicate = true;
    }

    if (!mounted) return;
    await playlistsBloc.dispatch(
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

class _AddSongsResultsList extends StatelessWidget {
  const _AddSongsResultsList({
    required this.hasQuery,
    required this.searchState,
    required this.localSongsAsync,
    required this.scrollController,
    required this.addedIds,
    required this.onAddSong,
  });

  final bool hasQuery;
  final LoadState<SearchResults> searchState;
  final LoadState<List<Song>> localSongsAsync;
  final ScrollController scrollController;
  final Set<String> addedIds;
  final ValueChanged<Song> onAddSong;

  @override
  Widget build(BuildContext context) {
    if (!hasQuery) {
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
            controller: scrollController,
            itemCount: songs.length,
            itemBuilder: (context, index) {
              final song = songs[index];
              return _AddSongResultTile(
                song: song,
                isAdded: addedIds.contains(songIdentity(song)),
                onAdd: () => onAddSong(song),
              );
            },
          );
        },
      );
    }

    return searchState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Search failed: $e')),
      data: (results) {
        if (results.local.isEmpty && results.youtube.isEmpty) {
          return const Center(child: Text('No results found.'));
        }

        final items = <_SectionItem>[
          if (results.local.isNotEmpty) ...[
            const _SectionItem.header('Local'),
            ...results.local.map(_SectionItem.song),
          ],
          if (results.youtube.isNotEmpty) ...[
            const _SectionItem.header('YouTube Music'),
            ...results.youtube.map(_SectionItem.song),
          ],
        ];

        return ListView.builder(
          controller: scrollController,
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            if (item.isHeader) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
                child: Text(
                  item.headerTitle!,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              );
            }
            final song = item.song!;
            return _AddSongResultTile(
              song: song,
              isAdded: addedIds.contains(songIdentity(song)),
              onAdd: () => onAddSong(song),
            );
          },
        );
      },
    );
  }
}

class _AddSongResultTile extends StatelessWidget {
  const _AddSongResultTile({
    required this.song,
    required this.isAdded,
    required this.onAdd,
  });

  final Song song;
  final bool isAdded;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: SongArtwork(
        imageUrl: song.thumbnailUrl,
        isYoutube: song.isYoutube,
      ),
      title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${song.artist} • ${song.album}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing:
          isAdded
              ? const Icon(Icons.check_circle_rounded, color: AppColors.success)
              : IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: onAdd,
              ),
    );
  }
}

class _DuplicateSongDialog extends StatelessWidget {
  const _DuplicateSongDialog({required this.songTitle});

  final String songTitle;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Song already in playlist'),
      content: Text(
        '"$songTitle" looks like it is already in this playlist.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(_DuplicateSongAction.skip),
          child: const Text('Skip duplicate'),
        ),
        FilledButton(
          onPressed:
              () => Navigator.of(context).pop(_DuplicateSongAction.addAnyway),
          child: const Text('Add anyway'),
        ),
      ],
    );
  }
}

class _SectionItem {
  const _SectionItem.header(this.headerTitle) : isHeader = true, song = null;
  const _SectionItem.song(this.song) : isHeader = false, headerTitle = null;

  final bool isHeader;
  final String? headerTitle;
  final Song? song;
}
