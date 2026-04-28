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
import '../../widgets/song_tile.dart';

enum _SearchSongAction {
  like,
  notInterested,
  addToPlaylist,
  playNext,
  addToQueue,
}

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submitSearch() {
    ref.read(searchProvider.notifier).search(_controller.text);
  }

  void _clearSearch() {
    _controller.clear();
    ref.read(searchProvider.notifier).search('');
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
      case _SearchSongAction.notInterested:
        if (song.isYoutube) {
          await ref.read(mixtapeFeedbackRepositoryProvider).recordSkip(song);
          _showSnack('Marked "${song.title}" as not interested.');
        } else {
          _showSnack('Not interested is used for YouTube recommendations.');
        }
      case _SearchSongAction.addToPlaylist:
        await _addToPlaylist(song);
      case _SearchSongAction.playNext:
        final manager = await ref.read(audioQueueManagerProvider.future);
        await manager.playNext(song);
        _showSnack('Will play "${song.title}" next.');
      case _SearchSongAction.addToQueue:
        final manager = await ref.read(audioQueueManagerProvider.future);
        await manager.addToQueue(song);
        _showSnack('Added "${song.title}" to queue.');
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

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: _SearchField(
                    controller: _controller,
                    showClear: _controller.text.isNotEmpty,
                    onSubmitted: _submitSearch,
                    onClear: _clearSearch,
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
                          onAction: _submitSearch,
                        ),
                    data: (results) {
                      if (results.local.isEmpty && results.youtube.isEmpty) {
                        final hasQuery = _controller.text.trim().isNotEmpty;
                        return _SearchStatus(
                          icon:
                              hasQuery
                                  ? Icons.music_off_rounded
                                  : Icons.search_rounded,
                          title: hasQuery ? 'No songs found' : 'Find a track',
                          message:
                              hasQuery
                                  ? 'Try a different title, artist, or spelling.'
                                  : 'Search your local library and YouTube Music.',
                        );
                      }

                      return ListView(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 132),
                        children: [
                          if (results.local.isNotEmpty)
                            _ResultSection(
                              title: 'Local',
                              songs: results.local,
                              onTap: (song) {
                                ref
                                    .read(nowPlayingProvider.notifier)
                                    .playSong(song, results.local);
                              },
                              onAction: _handleSongAction,
                            ),
                          if (results.youtube.isNotEmpty)
                            _ResultSection(
                              title: 'YouTube Music',
                              songs: results.youtube,
                              onTap: (song) {
                                ref
                                    .read(nowPlayingProvider.notifier)
                                    .playSong(song, results.youtube);
                              },
                              onAction: _handleSongAction,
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
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.showClear,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool showClear;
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
          suffixIcon:
              showClear
                  ? IconButton(
                    tooltip: 'Clear search',
                    onPressed: onClear,
                    icon: const Icon(Icons.close_rounded),
                  )
                  : null,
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: '$title (${songs.length})'),
          ...songs.map(
            (song) => DecoratedBox(
              decoration: BoxDecoration(
                color:
                    song.isYoutube
                        ? AppColors.surface.withValues(alpha: 0.18)
                        : Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.brightLight.withValues(alpha: 0.04),
                  ),
                ),
              ),
              child: SongTile(
                song: song,
                onTap: () => onTap(song),
                trailing: _SearchSongMenu(
                  onSelected: (action) => onAction(action, song),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchSongMenu extends StatelessWidget {
  const _SearchSongMenu({required this.onSelected});

  final ValueChanged<_SearchSongAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_SearchSongAction>(
      tooltip: 'Song options',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: onSelected,
      itemBuilder:
          (context) => const [
            PopupMenuItem(
              value: _SearchSongAction.like,
              child: _MenuRow(
                icon: Icons.favorite_border_rounded,
                text: 'Like',
              ),
            ),
            PopupMenuItem(
              value: _SearchSongAction.notInterested,
              child: _MenuRow(
                icon: Icons.block_rounded,
                text: 'Not interested',
              ),
            ),
            PopupMenuItem(
              value: _SearchSongAction.addToPlaylist,
              child: _MenuRow(
                icon: Icons.playlist_add_rounded,
                text: 'Add to playlist',
              ),
            ),
            PopupMenuItem(
              value: _SearchSongAction.playNext,
              child: _MenuRow(icon: Icons.skip_next_rounded, text: 'Play next'),
            ),
            PopupMenuItem(
              value: _SearchSongAction.addToQueue,
              child: _MenuRow(
                icon: Icons.queue_music_rounded,
                text: 'Add to queue',
              ),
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
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: AppColors.brightLight.withValues(alpha: 0.92),
          fontWeight: FontWeight.w700,
        ),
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
