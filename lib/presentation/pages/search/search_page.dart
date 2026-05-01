import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/mixtape_feedback_repository.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/now_playing_provider.dart';
import '../../../providers/playlist_provider.dart';
import '../../../providers/search_provider.dart';
import '../../../providers/song_provider.dart';
import '../../../services/cache/youtube_cache_service.dart';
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
  final index = songs.indexWhere((song) => song.id == selected.id);
  if (index == -1) return [selected];

  final start = (index - 5).clamp(0, songs.length);
  final end = (index + 26).clamp(0, songs.length);
  final window = songs.sublist(start, end);
  if (!window.any((song) => song.id == selected.id)) {
    return [selected, ...window];
  }
  return window;
}

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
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
    ref
        .read(searchProvider(SearchScope.main).notifier)
        .search(_controller.text);
  }

  void _submitLinkSearch() {
    final link = _linkController.text.trim();
    if (link.isEmpty) return;
    _showLinkSearch = true;
    _linkSearchActive = true;
    ref.read(searchProvider(SearchScope.main).notifier).search(link);
  }

  void _retrySearch() {
    _linkSearchActive ? _submitLinkSearch() : _submitSearch();
  }

  void _clearSearch() {
    _controller.clear();
    _linkSearchActive = false;
    ref.read(searchProvider(SearchScope.main).notifier).search('');
  }

  void _clearLinkSearch() {
    _linkController.clear();
    if (_linkSearchActive) {
      _linkSearchActive = false;
      ref.read(searchProvider(SearchScope.main).notifier).search('');
    }
  }

  void _toggleLinkSearch() {
    setState(() => _showLinkSearch = !_showLinkSearch);
  }

  void _searchSuggestion(String query) {
    _linkSearchActive = false;
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    ref.read(searchProvider(SearchScope.main).notifier).search(query);
  }

  Future<void> _handleSongAction(_SearchSongAction action, Song song) async {
    switch (action) {
      case _SearchSongAction.like:
        final favorites = await ref.read(favoriteSongsProvider.future);
        final songKey = song.youtubeId ?? song.id;
        final alreadyLiked = favorites.any(
          (favorite) =>
              favorite.id == song.id ||
              (favorite.youtubeId ?? favorite.id) == songKey,
        );
        if (!alreadyLiked) {
          await ref.read(songSyncProvider.notifier).toggleFavorite(song);
        }
        _showSnack(
          alreadyLiked
              ? '"${song.title}" is already liked.'
              : 'Liked "${song.title}".',
        );
        return;
      case _SearchSongAction.notInterested:
        if (song.isYoutube) {
          await ref.read(mixtapeFeedbackRepositoryProvider).recordSkip(song);
          _showSnack('Marked "${song.title}" as not interested.');
        } else {
          _showSnack('Not interested is used for YouTube recommendations.');
        }
        return;
      case _SearchSongAction.addToPlaylist:
        await _addToPlaylist(song);
        return;
      case _SearchSongAction.playNext:
        final manager = await ref.read(audioQueueManagerProvider.future);
        await manager.playNext(song);
        _showSnack('Will play "${song.title}" next.');
        return;
      case _SearchSongAction.addToQueue:
        final manager = await ref.read(audioQueueManagerProvider.future);
        await manager.addToQueue(song);
        _showSnack('Added "${song.title}" to queue.');
        return;
      case _SearchSongAction.download:
        final service = await ref.read(youtubeCacheServiceProvider.future);
        unawaited(service.queueDownload(song));
        _showSnack('Downloading "${song.title}" for offline playback.');
        return;
      case _SearchSongAction.removeDownload:
        final service = await ref.read(youtubeCacheServiceProvider.future);
        await service.removeCachedSong(song);
        _showSnack('Removed offline cache for "${song.title}".');
        return;
    }
  }

  Future<void> _addToPlaylist(Song song) async {
    final repository = ref.read(playlistRepositoryProvider);
    final playlists =
        (await repository.getAll())
            .where((playlist) => !playlist.isSystem)
            .toList();

    final playlistId =
        playlists.isEmpty
            ? await _createPlaylist()
            : await _selectPlaylist(playlists);
    if (playlistId == null) return;

    await ref
        .read(playlistMutationsProvider.notifier)
        .addSongModel(playlistId, song);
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
    if (playlistName.isEmpty) return null;
    return ref.read(playlistRepositoryProvider).create(playlistName);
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
    final searchState = ref.watch(searchProvider(SearchScope.main));
    final favorites = ref.watch(favoriteSongsProvider).value ?? const <Song>[];

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Search',
                        style: Theme.of(context).textTheme.displaySmall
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
                            (filter) => setState(() => _filter = filter),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: searchState.when(
                    loading:
                        () => const _SearchStatus(
                          icon: Icons.search_rounded,
                          title: 'Searching...',
                          message:
                              'Looking through your library and YouTube Music.',
                          showSpinner: true,
                        ),
                    error:
                        (error, _) => _SearchStatus(
                          icon: Icons.cloud_off_rounded,
                          title: 'Search failed',
                          message: '$error',
                          actionLabel: 'Try again',
                          onAction: _retrySearch,
                        ),
                    data: (results) {
                      final filtered = _filteredResults(results, favorites);
                      if (filtered.local.isEmpty && filtered.youtube.isEmpty) {
                        final hasQuery =
                            _controller.text.trim().isNotEmpty ||
                            (_linkSearchActive &&
                                _linkController.text.trim().isNotEmpty);
                        if (!hasQuery) {
                          return _SearchDiscovery(onQuery: _searchSuggestion);
                        }
                        return _SearchStatus(
                          icon:
                              hasQuery
                                  ? Icons.music_off_rounded
                                  : Icons.search_rounded,
                          title: hasQuery ? 'No songs found' : 'Find a track',
                          message:
                              hasQuery
                                  ? 'Try a different title, artist, spelling, or YouTube link.'
                                  : 'Search your local library and YouTube Music, or paste a YouTube link.',
                        );
                      }

                      return CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 132),
                            sliver: SliverMainAxisGroup(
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
                                      ref
                                          .read(nowPlayingProvider.notifier)
                                          .playSong(song, queue);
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
                                      ref
                                          .read(nowPlayingProvider.notifier)
                                          .playSong(song, queue);
                                    },
                                    onAction: _handleSongAction,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
  final selectedIndex = songs.indexWhere((song) => song.id == selected.id);
  debugPrint(
    '[SearchPlayback] scope=$scope results=${songs.length} '
    'queue=${queue.length} selectedIndex=$selectedIndex id=${selected.id}',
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

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _SearchDiscovery extends StatelessWidget {
  const _SearchDiscovery({required this.onQuery});

  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 132),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surfaceGlass.withValues(alpha: 0.52),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                      'Sad',
                      'Energy',
                    ].map((query) {
                      return ActionChip(
                        avatar: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 18,
                        ),
                        label: Text(query),
                        onPressed: () => onQuery(query),
                      );
                    }).toList(),
              ),
            ],
          ),
        ),
      ],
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
    this.showSpinner = false,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool showSpinner;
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
              if (showSpinner)
                const SizedBox(
                  width: 34,
                  height: 34,
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              else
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
