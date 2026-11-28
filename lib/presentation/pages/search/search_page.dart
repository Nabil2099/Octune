import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/command_result.dart';
import '../../../core/state/load_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../data/repositories/song_repository.dart';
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
import '../../widgets/song_tile.dart';

enum _SearchSongAction {
  like,
  notInterested,
  addToPlaylist,
  playNext,
  addToQueue,
  download,
  removeDownload,
}

enum _SearchFilter { all, local, youtube, favorites }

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
  _SearchFilter _filter = _SearchFilter.all;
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
    _linkSearchActive = false;
    context.read<SearchBloc>().add(
      SearchRequested(SearchScope.main, _controller.text),
    );
  }

  void _submitLinkSearch() {
    final link = _linkController.text.trim();
    if (link.isEmpty) return;
    _showLinkSearch = true;
    _linkSearchActive = true;
    context.read<SearchBloc>().add(SearchRequested(SearchScope.main, link));
  }

  void _retrySearch() {
    _linkSearchActive ? _submitLinkSearch() : _submitSearch();
  }

  void _clearSearch() {
    _controller.clear();
    _linkSearchActive = false;
    context.read<SearchBloc>().add(SearchRequested(SearchScope.main, ''));
  }

  void _clearLinkSearch() {
    _linkController.clear();
    if (_linkSearchActive) {
      _linkSearchActive = false;
      context.read<SearchBloc>().add(SearchRequested(SearchScope.main, ''));
    }
  }

  void _toggleLinkSearch() {
    setState(() => _showLinkSearch = !_showLinkSearch);
  }

  void _searchSuggestion(String query) {
    _linkSearchActive = false;
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    context.read<SearchBloc>().add(SearchRequested(SearchScope.main, query));
  }

  Future<void> _handleSongAction(_SearchSongAction action, Song song) async {
    switch (action) {
      case _SearchSongAction.like:
        final favorites = await context
            .read<SongRepository>()
            .getAllSongs()
            .then((songs) => songs.where((song) => song.isFavorite).toList());
        final songKey = song.youtubeId ?? song.id;
        final alreadyLiked = favorites.any(
          (favorite) =>
              favorite.id == song.id ||
              (favorite.youtubeId ?? favorite.id) == songKey,
        );
        if (!mounted) return;
        if (!alreadyLiked) {
          await context.read<LibraryBloc>().dispatch(FavoriteToggled(song));
        }
        _showSnack(
          alreadyLiked
              ? '"${song.title}" is already liked.'
              : 'Liked "${song.title}".',
        );
        return;
      case _SearchSongAction.notInterested:
        if (song.isYoutube) {
          await context.read<DiscoveryBloc>().dispatch(
            DiscoveryFeedbackRequested(song, DiscoveryFeedbackAction.skip),
          );
          _showSnack('Marked "${song.title}" as not interested.');
        } else {
          _showSnack('Not interested is used for YouTube recommendations.');
        }
        return;
      case _SearchSongAction.addToPlaylist:
        await _addToPlaylist(song);
        return;
      case _SearchSongAction.playNext:
        await context.read<PlayerBloc>().dispatch(QueuePlayNextRequested(song));
        _showSnack('Will play "${song.title}" next.');
        return;
      case _SearchSongAction.addToQueue:
        await context.read<PlayerBloc>().dispatch(QueueAddRequested(song));
        _showSnack('Added "${song.title}" to queue.');
        return;
      case _SearchSongAction.download:
        final downloads = context.read<SmartDownloadsBloc>();
        downloads.add(DownloadSongsRequested([song]));
        _showSnack('Downloading "${song.title}" for offline playback.');
        return;
      case _SearchSongAction.removeDownload:
        final downloads = context.read<SmartDownloadsBloc>();
        await downloads.dispatch(CachedSongRemovalRequested(song));
        _showSnack('Removed offline cache for "${song.title}".');
        return;
    }
  }

  Future<void> _addToPlaylist(Song song) async {
    final repository = context.read<PlaylistRepository>();
    final playlists =
        (await repository.getAll())
            .where((playlist) => !playlist.isSystem)
            .toList();

    if (!mounted) return;
    final playlistId =
        playlists.isEmpty
            ? await _createPlaylist()
            : await _selectPlaylist(playlists);
    if (playlistId == null || !mounted) return;

    await context.read<PlaylistsBloc>().dispatch(
      PlaylistSongAdded(playlistId, song),
    );
    _showSnack('Added "${song.title}" to playlist.');
  }

  Future<int?> _selectPlaylist(List<Playlist> playlists) {
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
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
                    Navigator.of(context).pop(await _createPlaylist());
                  },
                ),
              ],
            ),
          ),
    );
  }

  Future<int?> _createPlaylist() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Create Playlist'),
            content: TextField(
              controller: controller,
              autofocus: true,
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
    controller.dispose();

    final playlistName = (name ?? '').trim();
    if (playlistName.isEmpty || !mounted) return null;
    return context.read<PlaylistsBloc>().dispatch(
      PlaylistCreated(playlistName),
    );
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
      _showLinkSearch = false;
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
            return Scaffold(
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 920),
                    child: CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Search',
                                  style: Theme.of(context)
                                      .textTheme
                                      .displaySmall
                                      ?.copyWith(fontWeight: FontWeight.w900),
                                ),
                                const SizedBox(height: 12),
                                _SearchField(
                                  controller: _controller,
                                  onSubmitted: _submitSearch,
                                  onClear: _clearSearch,
                                ),
                                const SizedBox(height: 8),
                                AnimatedCrossFade(
                                  duration: const Duration(milliseconds: 220),
                                  crossFadeState:
                                      _showLinkSearch
                                          ? CrossFadeState.showSecond
                                          : CrossFadeState.showFirst,
                                  firstChild: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FilledButton.tonalIcon(
                                      onPressed: _toggleLinkSearch,
                                      icon: const Icon(Icons.link_rounded),
                                      label: const Text('Paste YouTube link'),
                                    ),
                                  ),
                                  secondChild: _YoutubeLinkField(
                                    controller: _linkController,
                                    onSubmitted: _submitLinkSearch,
                                    onClear: _clearLinkSearch,
                                    onCollapse: _toggleLinkSearch,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _SearchFilters(
                                  selected: _filter,
                                  onSelected:
                                      (filter) =>
                                          setState(() => _filter = filter),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ...searchState.when(
                          loading:
                              () => [
                                const SliverFillRemaining(
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                              ],
                          error:
                              (error, stack) => [
                                SliverFillRemaining(
                                  child: _SearchStatus(
                                    icon: Icons.error_outline_rounded,
                                    title: 'Search Failed',
                                    message: error.toString(),
                                    actionLabel: 'Retry',
                                    onAction: _retrySearch,
                                  ),
                                ),
                              ],
                          data: (results) {
                            final filtered = _filteredResults(
                              results,
                              favorites,
                            );
                            if (filtered.local.isEmpty &&
                                filtered.youtube.isEmpty) {
                              final hasQuery =
                                  _controller.text.trim().isNotEmpty ||
                                  (_linkSearchActive &&
                                      _linkController.text.trim().isNotEmpty);
                              if (!hasQuery) {
                                return [
                                  SliverToBoxAdapter(
                                    child: _SearchDiscovery(
                                      onQuery: _searchSuggestion,
                                    ),
                                  ),
                                ];
                              }
                              return [
                                const SliverFillRemaining(
                                  child: _SearchStatus(
                                    icon: Icons.music_off_rounded,
                                    title: 'No Results',
                                    message:
                                        'Try searching local files or YouTube Music.',
                                  ),
                                ),
                              ];
                            }

                            return [
                              SliverMainAxisGroup(
                                slivers: [
                                  if (filtered.local.isNotEmpty)
                                    _ResultSection(
                                      title:
                                          _filter == _SearchFilter.favorites
                                              ? 'Favorites'
                                              : 'Local',
                                      songs: filtered.local,
                                      onTap: (song) {
                                        final queue = buildPlaybackWindow(
                                          filtered.local,
                                          song,
                                        );
                                        _debugPlaybackTap(
                                          scope: 'local',
                                          songs: filtered.local,
                                          queue: queue,
                                          selected: song,
                                        );
                                        context.read<PlayerBloc>().add(
                                          PlaySongRequested(song, queue),
                                        );
                                      },
                                      onAction: _handleSongAction,
                                    ),
                                  if (filtered.youtube.isNotEmpty)
                                    _ResultSection(
                                      title: 'YouTube Music',
                                      songs: filtered.youtube,
                                      onTap: (song) {
                                        final queue = buildPlaybackWindow(
                                          filtered.youtube,
                                          song,
                                        );
                                        _debugPlaybackTap(
                                          scope: 'youtube',
                                          songs: filtered.youtube,
                                          queue: queue,
                                          selected: song,
                                        );
                                        context.read<PlayerBloc>().add(
                                          PlaySongRequested(song, queue),
                                        );
                                      },
                                      onAction: _handleSongAction,
                                    ),
                                ],
                              ),
                            ];
                          },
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
      _SearchFilter.all => results,
      _SearchFilter.local => SearchResults(
        local: results.local.where((song) => song.isLocal).toList(),
        youtube: const [],
      ),
      _SearchFilter.youtube => SearchResults(
        local: const [],
        youtube: results.youtube,
      ),
      _SearchFilter.favorites => SearchResults(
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

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => onSubmitted(),
        style: Theme.of(context).textTheme.bodyLarge,
        decoration: InputDecoration(
          hintText: 'Search songs, artists, albums...',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Clear search',
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded),
              );
            },
          ),
          filled: true,
          fillColor: AppColors.surfaceContainer.withValues(alpha: 0.72),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(
              color: AppColors.brightLight.withValues(alpha: 0.08),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(
              color: AppColors.brightLight.withValues(alpha: 0.08),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.primary,
              width: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}

class _YoutubeLinkField extends StatelessWidget {
  const _YoutubeLinkField({
    required this.controller,
    required this.onSubmitted,
    required this.onClear,
    required this.onCollapse,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final VoidCallback onClear;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        keyboardType: TextInputType.url,
        onSubmitted: (_) => onSubmitted(),
        style: Theme.of(context).textTheme.bodyMedium,
        decoration: InputDecoration(
          hintText: 'Paste YouTube link',
          prefixIcon: const Icon(Icons.link_rounded),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasText)
                    IconButton(
                      tooltip: 'Clear YouTube link',
                      onPressed: onClear,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  IconButton(
                    tooltip: 'Find YouTube track',
                    onPressed: hasText ? onSubmitted : null,
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                  IconButton(
                    tooltip: 'Hide YouTube link field',
                    onPressed: onCollapse,
                    icon: const Icon(Icons.keyboard_arrow_up_rounded),
                  ),
                ],
              );
            },
          ),
          filled: true,
          fillColor: AppColors.surface.withValues(alpha: 0.34),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: AppColors.brightLight.withValues(alpha: 0.08),
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: AppColors.brightLight.withValues(alpha: 0.08),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.82),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchFilters extends StatelessWidget {
  const _SearchFilters({required this.selected, required this.onSelected});

  final _SearchFilter selected;
  final ValueChanged<_SearchFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChipButton(
            label: 'All',
            selected: selected == _SearchFilter.all,
            onTap: () => onSelected(_SearchFilter.all),
          ),
          _FilterChipButton(
            label: 'Local',
            selected: selected == _SearchFilter.local,
            onTap: () => onSelected(_SearchFilter.local),
          ),
          _FilterChipButton(
            label: 'YouTube',
            selected: selected == _SearchFilter.youtube,
            onTap: () => onSelected(_SearchFilter.youtube),
          ),
          _FilterChipButton(
            label: 'Favorites',
            selected: selected == _SearchFilter.favorites,
            onTap: () => onSelected(_SearchFilter.favorites),
          ),
        ],
      ),
    );
  }
}

class _FilterChipButton extends StatefulWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FilterChipButton> createState() => _FilterChipButtonState();
}

class _FilterChipButtonState extends State<_FilterChipButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    if (widget.selected) {
      _glowController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _FilterChipButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected) {
      if (widget.selected) {
        _glowController.repeat(reverse: true);
      } else {
        _glowController.stop();
      }
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: AnimatedBuilder(
        animation: _glowController,
        builder: (context, child) {
          final glowVal = _glowController.value;
          final borderGlowColor =
              Color.lerp(
                const Color(0xFF00FFCC), // Bioluminescent neon cyan
                const Color(0xFF00BFFF), // Deep-sea teal/blue
                glowVal,
              )!;

          return GestureDetector(
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: widget.selected ? 1.05 : 1.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color:
                      widget.selected
                          ? colorScheme.primary.withValues(alpha: 0.16)
                          : AppColors.surfaceGlass.withValues(alpha: 0.4),
                  border: Border.all(
                    color:
                        widget.selected
                            ? borderGlowColor.withValues(alpha: 0.8)
                            : AppColors.borderSubtle,
                    width: widget.selected ? 1.6 : 1.0,
                  ),
                  boxShadow:
                      widget.selected
                          ? [
                            BoxShadow(
                              color: borderGlowColor.withValues(
                                alpha: 0.15 + (glowVal * 0.18),
                              ),
                              blurRadius: 10 + (glowVal * 8),
                              spreadRadius: 1 + (glowVal * 1.5),
                            ),
                          ]
                          : null,
                ),
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontWeight:
                        widget.selected ? FontWeight.w900 : FontWeight.w500,
                    color:
                        widget.selected
                            ? colorScheme.primary
                            : AppColors.textMuted,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SearchDiscovery extends StatelessWidget {
  const _SearchDiscovery({required this.onQuery});

  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 132),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surfaceGlass.withValues(alpha: 0.52),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.travel_explore_rounded,
              size: 42,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'Find your next track',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Search your local library and YouTube Music, or explore a mood.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  const [
                    'Chill',
                    'Focus',
                    'Workout',
                    'Night Drive',
                    'Energy',
                  ].map((query) {
                    return ActionChip(
                      avatar: const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: Text(query),
                      onPressed: () => onQuery(query),
                    );
                  }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultSection extends StatelessWidget {
  const _ResultSection({
    required this.title,
    required this.songs,
    required this.onTap,
    required this.onAction,
  });

  final String title;
  final List<Song> songs;
  final ValueChanged<Song> onTap;
  final Future<void> Function(_SearchSongAction action, Song song) onAction;

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: _SectionTitle(title: '$title (${songs.length})'),
        ),
        SliverList.builder(
          itemCount: songs.length,
          itemBuilder: (context, index) {
            final song = songs[index];
            return SongTile(
              song: song,
              onTap: () => onTap(song),
              trailing: _SearchSongMenu(
                song: song,
                onSelected: (action) => onAction(action, song),
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
      ],
    );
  }
}

class _SearchSongMenu extends StatelessWidget {
  const _SearchSongMenu({required this.song, required this.onSelected});

  final Song song;
  final ValueChanged<_SearchSongAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_SearchSongAction>(
      tooltip: 'Song options',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: onSelected,
      itemBuilder:
          (context) => [
            const PopupMenuItem(
              value: _SearchSongAction.like,
              child: _MenuRow(
                icon: Icons.favorite_border_rounded,
                text: 'Like',
              ),
            ),
            const PopupMenuItem(
              value: _SearchSongAction.notInterested,
              child: _MenuRow(
                icon: Icons.block_rounded,
                text: 'Not interested',
              ),
            ),
            const PopupMenuItem(
              value: _SearchSongAction.addToPlaylist,
              child: _MenuRow(
                icon: Icons.playlist_add_rounded,
                text: 'Add to playlist',
              ),
            ),
            const PopupMenuItem(
              value: _SearchSongAction.playNext,
              child: _MenuRow(icon: Icons.skip_next_rounded, text: 'Play next'),
            ),
            const PopupMenuItem(
              value: _SearchSongAction.addToQueue,
              child: _MenuRow(
                icon: Icons.queue_music_rounded,
                text: 'Add to queue',
              ),
            ),
            if (song.isYoutube && song.cacheStatus == SongCacheStatus.cached)
              const PopupMenuItem(
                value: _SearchSongAction.removeDownload,
                child: _MenuRow(
                  icon: Icons.delete_sweep_rounded,
                  text: 'Remove download',
                ),
              )
            else if (song.isYoutube)
              const PopupMenuItem(
                value: _SearchSongAction.download,
                child: _MenuRow(icon: Icons.download_rounded, text: 'Download'),
              ),
          ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [Icon(icon, size: 20), const SizedBox(width: 12), Text(text)],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.brightLight.withValues(alpha: 0.92),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchStatus extends StatelessWidget {
  const _SearchStatus({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 42,
                color: AppColors.brightLight.withValues(alpha: 0.58),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.brightLight.withValues(alpha: 0.72),
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
