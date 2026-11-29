import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/command_result.dart';
import '../../../core/state/load_state.dart';
import '../../../data/models/song.dart';
import '../../../features/audio/application/player_bloc.dart';
import '../../../features/audio/application/player_event.dart';
import '../../../features/discovery/application/discovery_bloc.dart';
import '../../../features/discovery/application/discovery_event.dart';
import '../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../features/downloads/application/smart_downloads_event.dart';
import '../../../features/library/application/library_bloc.dart';
import '../../../features/library/application/library_event.dart';
import '../../../features/library/application/library_state.dart';
import '../../../features/playlists/application/playlists_bloc.dart';
import '../../../features/playlists/application/playlists_event.dart';
import '../../../features/search/application/search_bloc.dart';
import '../../../features/search/application/search_event.dart';
import '../../../features/search/application/search_state.dart';
import '../../../services/audio/audio_queue_manager.dart';
import '../../widgets/playlist_dialogs.dart';
import 'widgets/search_inputs.dart';
import 'widgets/search_results_view.dart';

const _maxContentWidth = 920.0;

List<Song> buildPlaybackWindow(List<Song> songs, Song selected) {
  final selectedIdentity = queueIdentityForSong(selected);
  final index = songs.indexWhere(
    (song) => queueIdentityForSong(song) == selectedIdentity,
  );
  if (index == -1) return [selected];

  final start = (index - 5).clamp(0, songs.length);
  final end = (index + 26).clamp(0, songs.length);
  final window = songs.sublist(start, end);
  if (!window.any((song) => queueIdentityForSong(song) == selectedIdentity)) {
    return [selected, ...window];
  }
  return window;
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  final TextEditingController _linkController = TextEditingController();
  SearchFilter _filter = SearchFilter.all;
  bool _linkSearchActive = false;
  bool _showLinkSearch = false;
  String? _lastAppliedInitialQuery;

  @override
  void initState() {
    super.initState();
    _applyInitialQueryAfterBuild(widget.initialQuery);
  }

  @override
  void didUpdateWidget(covariant SearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery) {
      _applyInitialQueryAfterBuild(widget.initialQuery);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _linkController.dispose();
    super.dispose();
  }

  void _submitSearch() {
    if (_linkSearchActive) {
      setState(() => _linkSearchActive = false);
    }
    context.read<SearchBloc>().add(
      SearchRequested(SearchScope.main, _controller.text),
    );
  }

  void _submitLinkSearch() {
    final link = _linkController.text.trim();
    if (link.isEmpty) return;
    setState(() {
      _showLinkSearch = true;
      _linkSearchActive = true;
    });
    context.read<SearchBloc>().add(SearchRequested(SearchScope.main, link));
  }

  void _retrySearch() {
    _linkSearchActive ? _submitLinkSearch() : _submitSearch();
  }

  void _clearSearch() {
    _controller.clear();
    if (_linkSearchActive) {
      setState(() => _linkSearchActive = false);
    }
    context.read<SearchBloc>().add(SearchRequested(SearchScope.main, ''));
  }

  void _clearLinkSearch() {
    _linkController.clear();
    if (_linkSearchActive) {
      setState(() => _linkSearchActive = false);
      context.read<SearchBloc>().add(SearchRequested(SearchScope.main, ''));
    }
  }

  void _toggleLinkSearch() {
    setState(() => _showLinkSearch = !_showLinkSearch);
  }

  void _searchSuggestion(String query) {
    if (_linkSearchActive) {
      setState(() => _linkSearchActive = false);
    }
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    context.read<SearchBloc>().add(SearchRequested(SearchScope.main, query));
  }

  void _playFromSection(String scope, List<Song> songs, Song selected) {
    final queue = buildPlaybackWindow(songs, selected);
    _debugPlaybackTap(
      scope: scope,
      songs: songs,
      queue: queue,
      selected: selected,
    );
    context.read<PlayerBloc>().add(PlaySongRequested(selected, queue));
  }

  Future<void> _handleSongAction(SearchSongAction action, Song song) async {
    switch (action) {
      case SearchSongAction.like:
        final libraryBloc = context.read<LibraryBloc>();
        final favorites = libraryBloc.state.favorites.value ?? const <Song>[];
        final songKey = song.youtubeId ?? song.id;
        final alreadyLiked = favorites.any(
          (favorite) =>
              favorite.id == song.id ||
              (favorite.youtubeId ?? favorite.id) == songKey,
        );
        if (!alreadyLiked) {
          await libraryBloc.dispatch(FavoriteToggled(song));
        }
        _showSnack(
          alreadyLiked
              ? '"${song.title}" is already liked.'
              : 'Liked "${song.title}".',
        );
      case SearchSongAction.notInterested:
        if (song.isYoutube) {
          await context.read<DiscoveryBloc>().dispatch(
            DiscoveryFeedbackRequested(song, DiscoveryFeedbackAction.skip),
          );
          _showSnack('Marked "${song.title}" as not interested.');
        } else {
          _showSnack('Not interested is used for YouTube recommendations.');
        }
      case SearchSongAction.addToPlaylist:
        await _addToPlaylist(song);
      case SearchSongAction.playNext:
        await context.read<PlayerBloc>().dispatch(QueuePlayNextRequested(song));
        _showSnack('Will play "${song.title}" next.');
      case SearchSongAction.addToQueue:
        await context.read<PlayerBloc>().dispatch(QueueAddRequested(song));
        _showSnack('Added "${song.title}" to queue.');
      case SearchSongAction.download:
        context.read<SmartDownloadsBloc>().add(DownloadSongsRequested([song]));
        _showSnack('Downloading "${song.title}" for offline playback.');
      case SearchSongAction.removeDownload:
        await context.read<SmartDownloadsBloc>().dispatch(
          CachedSongRemovalRequested(song),
        );
        _showSnack('Removed offline cache for "${song.title}".');
    }
  }

  Future<void> _addToPlaylist(Song song) async {
    final playlistsBloc = context.read<PlaylistsBloc>();
    final playlists = playlistsBloc.state.userPlaylists;

    Future<int?> createAndSelect() async {
      final name = await showPlaylistNameDialog(
        context,
        title: 'Create Playlist',
        confirmLabel: 'Create',
      );
      final playlistName = (name ?? '').trim();
      if (playlistName.isEmpty || !mounted) return null;
      return playlistsBloc.dispatch(PlaylistCreated(playlistName));
    }

    final playlistId =
        playlists.isEmpty
            ? await createAndSelect()
            : await showPlaylistPickerSheet(
              context,
              playlists: playlists,
              onCreateAndSelect: createAndSelect,
            );
    if (playlistId == null || !mounted) return;

    await playlistsBloc.dispatch(PlaylistSongAdded(playlistId, song));
    _showSnack('Added "${song.title}" to playlist.');
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _applyInitialQueryAfterBuild(String? query) {
    final q = query?.trim() ?? '';
    if (q.isEmpty || q == _lastAppliedInitialQuery) return;
    _lastAppliedInitialQuery = q;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _linkController.clear();
      setState(() => _showLinkSearch = false);
      _controller.text = q;
      _controller.selection = TextSelection.collapsed(offset: q.length);
      _submitSearch();
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<SearchBloc, SearchState, LoadState<SearchResults>>(
      selector: (state) => state.main,
      builder: (context, searchState) {
        return BlocSelector<LibraryBloc, LibraryState, List<Song>>(
          selector: (state) => state.favorites.value ?? const <Song>[],
          builder: (context, favorites) {
            final filtered = searchState.value.let(
              (results) => _filteredResults(results, favorites),
            );
            final hasQuery =
                _controller.text.trim().isNotEmpty ||
                (_linkSearchActive && _linkController.text.trim().isNotEmpty);

            return Scaffold(
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                    child: CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(
                          child: SearchHeader(
                            searchController: _controller,
                            linkController: _linkController,
                            showLinkSearch: _showLinkSearch,
                            selectedFilter: _filter,
                            onSearchSubmitted: _submitSearch,
                            onSearchClear: _clearSearch,
                            onLinkSubmitted: _submitLinkSearch,
                            onLinkClear: _clearLinkSearch,
                            onToggleLinkSearch: _toggleLinkSearch,
                            onFilterSelected:
                                (filter) => setState(() => _filter = filter),
                          ),
                        ),
                        ...buildSearchResultSlivers(
                          searchState: searchState,
                          filteredResults: filtered,
                          selectedFilter: _filter,
                          hasQuery: hasQuery,
                          onRetry: _retrySearch,
                          onSuggestionQuery: _searchSuggestion,
                          onPlaySong: _playFromSection,
                          onSongAction: _handleSongAction,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  SearchResults _filteredResults(SearchResults results, List<Song> favorites) {
    final favoriteKeys = {
      for (final song in favorites) song.youtubeId ?? song.id,
      for (final song in favorites) song.id,
    };
    return switch (_filter) {
      SearchFilter.all => results,
      SearchFilter.local => SearchResults(
        local: results.local.where((song) => song.isLocal).toList(),
        youtube: const [],
      ),
      SearchFilter.youtube => SearchResults(
        local: const [],
        youtube: results.youtube,
      ),
      SearchFilter.favorites => SearchResults(
        local:
            results.combined
                .where(
                  (song) => favoriteKeys.contains(song.youtubeId ?? song.id),
                )
                .toList(),
        youtube: const [],
      ),
    };
  }
}

extension<T> on T? {
  R? let<R>(R Function(T value) transform) {
    final value = this;
    return value == null ? null : transform(value);
  }
}

void _debugPlaybackTap({
  required String scope,
  required List<Song> songs,
  required List<Song> queue,
  required Song selected,
}) {
  if (!kDebugMode) return;
  final selectedIdentity = queueIdentityForSong(selected);
  final selectedIndex = songs.indexWhere(
    (song) => queueIdentityForSong(song) == selectedIdentity,
  );
  debugPrint(
    '[SearchPlayback] scope=$scope results=${songs.length} '
    'queue=${queue.length} selectedIndex=$selectedIndex id=$selectedIdentity',
  );
}
