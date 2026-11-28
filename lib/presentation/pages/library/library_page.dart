import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/state/command_result.dart';
import '../../../core/state/load_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/discovery.dart';
import '../../../data/models/playlist.dart';
import '../../../data/models/smart_playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/playlist_playback_state_repository.dart';
import '../../../data/repositories/playlist_repository.dart';
import '../../../features/audio/application/player_bloc.dart';
import '../../../features/audio/application/player_event.dart';
import '../../../features/audio/application/player_state.dart';
import '../../../features/discovery/application/discovery_bloc.dart';
import '../../../features/discovery/application/discovery_event.dart';
import '../../../features/discovery/application/discovery_state.dart';
import '../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../features/downloads/application/smart_downloads_event.dart';
import '../../../features/history/application/history_bloc.dart';
import '../../../features/history/application/history_state.dart';
import '../../../features/library/application/library_bloc.dart';
import '../../../features/library/application/library_event.dart';
import '../../../features/library/application/library_state.dart';
import '../../../features/playlists/application/playlists_bloc.dart';
import '../../../features/playlists/application/playlists_event.dart';
import '../../../features/playlists/application/playlists_state.dart';
import '../../widgets/playlist_card.dart';
import '../../widgets/song_artwork.dart';
import '../../widgets/song_tile.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showRefresh = _tabController.index == 2;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          if (showRefresh)
            IconButton.filled(
              onPressed: () {
                context.read<DiscoveryBloc>().add(DiscoveryRefreshed());
              },
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh Discovery',
            ),
          IconButton.filledTonal(
            onPressed: () async {
              final controller = TextEditingController();
              final name = await showDialog<String>(
                context: context,
                builder:
                    (context) => AlertDialog(
                      title: const Text('Create Playlist'),
                      content: TextField(
                        controller: controller,
                        decoration: const InputDecoration(
                          hintText: 'Playlist name',
                        ),
                      ),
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
                          child: const Text('Create'),
                        ),
                      ],
                    ),
              );

              final playlistName = (name ?? '').trim();
              if (playlistName.isEmpty || !context.mounted) return;
              await context.read<PlaylistsBloc>().dispatch(
                PlaylistCreated(playlistName),
              );
            },
            icon: const Icon(Icons.playlist_add_rounded),
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Favorites'),
            Tab(text: 'Playlists'),
            Tab(text: 'Mixtape'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [_FavoritesTab(), _PlaylistsTab(), _MixtapeTab()],
      ),
    );
  }
}

class _MixtapeTab extends StatelessWidget {
  const _MixtapeTab();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<HistoryBloc, HistoryState, List<Song>?>(
      selector: (state) => state.recent.value,
      builder: (context, recentlyPlayed) {
        final youtubeSeeds =
            (recentlyPlayed ?? const <Song>[])
                .where((song) => song.isYoutube)
                .take(5)
                .toList();

        if (youtubeSeeds.isEmpty) {
          return const _CenteredMessage(
            message: 'Play a few YouTube songs to build your Mixtape.',
          );
        }

        return BlocBuilder<DiscoveryBloc, DiscoveryState>(
          buildWhen:
              (previous, current) =>
                  previous.mode != current.mode ||
                  previous.controls != current.controls ||
                  previous.dashboard != current.dashboard ||
                  previous.feedback != current.feedback,
          builder: (context, discovery) {
            final selectedMode = discovery.mode;
            final controls =
                discovery.controls.value ?? const DiscoveryControlsState();
            final discoveryAsync = discovery.dashboard;
            final feedback = discovery.feedback.value ?? const [];

            final likedById = {
              for (final item in feedback) item.youtubeId: item.liked,
            };

            return discoveryAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error:
                  (error, _) =>
                      Center(child: Text('Failed to build Discovery: $error')),
              data: (response) {
                if (response.sections.isEmpty) {
                  return _DiscoveryEmptyState(
                    seeds: youtubeSeeds,
                    onRefresh:
                        () => context.read<DiscoveryBloc>().add(
                          DiscoveryRefreshed(),
                        ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 120),
                  children: [
                    _CurrentVibeHeader(seeds: youtubeSeeds),
                    const SizedBox(height: 12),
                    _DiscoveryControlsPanel(
                      controls: controls,
                      suggestedArtists:
                          response.allSongs
                              .map((song) => song.artist)
                              .toSet()
                              .toList(),
                      onNoveltyChanged:
                          (value) => context.read<DiscoveryBloc>().add(
                            DiscoveryNoveltyChanged(value),
                          ),
                      onEnergyChanged:
                          (value) => context.read<DiscoveryBloc>().add(
                            DiscoveryEnergyChanged(value),
                          ),
                      onVocalBiasChanged:
                          (value) => context.read<DiscoveryBloc>().add(
                            DiscoveryVocalBiasChanged(value),
                          ),
                      onAvoidArtist:
                          (artist) => context.read<DiscoveryBloc>().add(
                            DiscoveryArtistToggled(artist),
                          ),
                      onApply:
                          () => context.read<DiscoveryBloc>().add(
                            DiscoveryRefreshed(),
                          ),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children:
                            DiscoveryMode.values.map((mode) {
                              final isSelected = selectedMode == mode;
                              final label = switch (mode) {
                                DiscoveryMode.mixtape => 'Mixtape',
                                DiscoveryMode.freshFinds => 'Fresh Finds',
                                DiscoveryMode.deepCuts => 'Deep Cuts',
                                DiscoveryMode.sameVibe => 'Same Vibe',
                                DiscoveryMode.trackRadio => 'Track Radio',
                              };
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(label),
                                  selected: isSelected,
                                  onSelected: (selected) {
                                    if (selected) {
                                      context.read<DiscoveryBloc>().add(
                                        DiscoveryRefreshed(mode: mode),
                                      );
                                    }
                                  },
                                ),
                              );
                            }).toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...response.sections.map((section) {
                      final queue =
                          section.items.map((item) => item.song).toList();
                      return _DiscoverySectionView(
                        section: section,
                        likedById: likedById,
                        onPlay: (item) {
                          context.read<PlayerBloc>().add(
                            PlaySongRequested(
                              item.song,
                              queue,
                              origin: PlaybackOrigin.mixtape,
                            ),
                          );
                        },
                      );
                    }),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _DiscoveryEmptyState extends StatelessWidget {
  const _DiscoveryEmptyState({required this.seeds, required this.onRefresh});

  final List<Song> seeds;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 28, 14, 120),
      children: [
        _CurrentVibeHeader(seeds: seeds),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: onRefresh,
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Build Discovery'),
        ),
      ],
    );
  }
}

class _CurrentVibeHeader extends StatelessWidget {
  const _CurrentVibeHeader({required this.seeds});

  final List<Song> seeds;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Current Vibe',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Built from your last ${seeds.length} YouTube ${seeds.length == 1 ? 'song' : 'songs'}.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: seeds.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final song = seeds[index];
                return Tooltip(
                  message: '${song.title} • ${song.artist}',
                  child: SongArtwork(
                    imageUrl: song.thumbnailUrl,
                    isYoutube: true,
                    size: 58,
                    borderRadius: 12,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoverySectionView extends StatelessWidget {
  const _DiscoverySectionView({
    required this.section,
    required this.likedById,
    required this.onPlay,
  });

  final DiscoverySection section;
  final Map<String, bool> likedById;
  final ValueChanged<DiscoveryItem> onPlay;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (section.subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 8),
              child: Text(
                section.subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.66),
                ),
              ),
            )
          else
            const SizedBox(height: 8),
          ...section.items.map((item) {
            return _DiscoveryTile(
              item: item,
              isLiked: likedById[item.song.youtubeId ?? item.song.id] ?? false,
              onPlay: () => onPlay(item),
            );
          }),
        ],
      ),
    );
  }
}

class _DiscoveryControlsPanel extends StatelessWidget {
  const _DiscoveryControlsPanel({
    required this.controls,
    required this.suggestedArtists,
    required this.onNoveltyChanged,
    required this.onEnergyChanged,
    required this.onVocalBiasChanged,
    required this.onAvoidArtist,
    required this.onApply,
  });

  final DiscoveryControlsState controls;
  final List<String> suggestedArtists;
  final ValueChanged<double> onNoveltyChanged;
  final ValueChanged<double> onEnergyChanged;
  final ValueChanged<double> onVocalBiasChanged;
  final ValueChanged<String> onAvoidArtist;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final artists =
        suggestedArtists
            .where((artist) => artist.trim().isNotEmpty)
            .take(8)
            .toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        children: [
          _TasteSlider(
            label: 'Fresh',
            trailingLabel: 'Familiar',
            value: 1 - controls.novelty,
            onChanged: (value) => onNoveltyChanged(1 - value),
          ),
          _TasteSlider(
            label: 'Chill',
            trailingLabel: 'Energy',
            value: controls.energy,
            onChanged: onEnergyChanged,
          ),
          _TasteSlider(
            label: 'Less vocals',
            trailingLabel: 'More vocals',
            value: (controls.vocalBias + 1) / 2,
            onChanged: (value) => onVocalBiasChanged((value * 2) - 1),
          ),
          if (artists.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children:
                    artists.map((artist) {
                      final selected = controls.avoidArtists.any(
                        (blocked) =>
                            blocked.toLowerCase() == artist.toLowerCase(),
                      );
                      return FilterChip(
                        label: Text(artist),
                        selected: selected,
                        avatar:
                            selected
                                ? const Icon(Icons.block_rounded, size: 16)
                                : null,
                        onSelected: (_) => onAvoidArtist(artist),
                      );
                    }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: onApply,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('Apply'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TasteSlider extends StatelessWidget {
  const _TasteSlider({
    required this.label,
    required this.trailingLabel,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String trailingLabel;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 88, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(0.0, 1.0),
            divisions: 4,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 92,
          child: Text(trailingLabel, textAlign: TextAlign.end),
        ),
      ],
    );
  }
}

class _DiscoveryTile extends StatelessWidget {
  const _DiscoveryTile({
    required this.item,
    required this.isLiked,
    required this.onPlay,
  });

  final DiscoveryItem item;
  final bool isLiked;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final song = item.song;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onPlay,
        leading: SongArtwork(
          imageUrl: song.thumbnailUrl,
          isYoutube: true,
          size: 50,
          borderRadius: 10,
        ),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Text(
              item.reason,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: AppColors.raspberry),
            ),
            if (item.badges.isNotEmpty) ...[
              const SizedBox(height: 5),
              Wrap(
                spacing: 5,
                runSpacing: 3,
                children:
                    item.badges.take(3).map((badge) {
                      return Chip(
                        label: Text(badge),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        labelStyle: Theme.of(context).textTheme.labelSmall,
                      );
                    }).toList(),
              ),
            ],
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: () async {
                await context.read<DiscoveryBloc>().dispatch(
                  DiscoveryFeedbackRequested(
                    song,
                    DiscoveryFeedbackAction.like,
                  ),
                );
                if (!song.isFavorite && context.mounted) {
                  await context.read<LibraryBloc>().dispatch(
                    FavoriteToggled(song),
                  );
                }
              },
              icon: Icon(
                isLiked ? Icons.thumb_up_rounded : Icons.thumb_up_alt_outlined,
              ),
              color: isLiked ? Theme.of(context).colorScheme.primary : null,
              tooltip: isLiked ? 'Liked for Discovery' : 'Like',
            ),
            IconButton(
              onPressed: () async {
                await context.read<DiscoveryBloc>().dispatch(
                  DiscoveryFeedbackRequested(
                    song,
                    DiscoveryFeedbackAction.notInterested,
                  ),
                );
                if (!context.mounted) return;
                context.read<DiscoveryBloc>().add(DiscoveryRefreshed());
              },
              icon: const Icon(Icons.thumb_down_alt_outlined),
              tooltip: 'Not interested',
            ),
            PopupMenuButton<_DiscoveryAction>(
              tooltip: 'Discovery actions',
              onSelected: (action) async {
                switch (action) {
                  case _DiscoveryAction.why:
                    _showDiscoveryReason(context, item);
                  case _DiscoveryAction.playNext:
                    await context.read<PlayerBloc>().dispatch(
                      QueuePlayNextRequested(song),
                    );
                  case _DiscoveryAction.addToQueue:
                    await context.read<PlayerBloc>().dispatch(
                      QueueAddRequested(song),
                    );
                  case _DiscoveryAction.notInterested:
                    await context.read<DiscoveryBloc>().dispatch(
                      DiscoveryFeedbackRequested(
                        song,
                        DiscoveryFeedbackAction.notInterested,
                      ),
                    );
                    if (!context.mounted) return;
                    context.read<DiscoveryBloc>().add(DiscoveryRefreshed());
                }
              },
              itemBuilder:
                  (context) => const [
                    PopupMenuItem(
                      value: _DiscoveryAction.why,
                      child: Text('Why this song?'),
                    ),
                    PopupMenuItem(
                      value: _DiscoveryAction.playNext,
                      child: Text('Play next'),
                    ),
                    PopupMenuItem(
                      value: _DiscoveryAction.addToQueue,
                      child: Text('Add to queue'),
                    ),
                    PopupMenuItem(
                      value: _DiscoveryAction.notInterested,
                      child: Text('Not interested'),
                    ),
                  ],
            ),
          ],
        ),
      ),
    );
  }
}

void _showDiscoveryReason(BuildContext context, DiscoveryItem item) {
  final song = item.song;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final explanation = item.explanation.entries.toList();
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                song.title,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(song.artist, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 14),
              Text(item.reason),
              if (item.badges.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children:
                      item.badges
                          .map((badge) => Chip(label: Text(badge)))
                          .toList(),
                ),
              ],
              if (explanation.isNotEmpty) ...[
                const SizedBox(height: 12),
                ...explanation.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('${entry.key}: ${entry.value}'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

enum _DiscoveryAction { why, playNext, addToQueue, notInterested }

enum _FavoriteSongAction {
  unlike,
  playNext,
  addToQueue,
  addToPlaylist,
  download,
  redownload,
}

class _FavoritesTab extends StatefulWidget {
  const _FavoritesTab();

  @override
  State<_FavoritesTab> createState() => _FavoritesTabState();
}

class _FavoritesTabState extends State<_FavoritesTab> {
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
        final favoriteSongsAsync = library.favorites;
        return favoriteSongsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error:
              (error, _) =>
                  Center(child: Text('Failed to load favorites: $error')),
          data: (favorites) {
            if (favorites.isEmpty) {
              return const _CenteredMessage(message: 'No favorite songs yet.');
            }
            final sortedFavorites = sortSongs(favorites, _sortMode);
            final continueState = library.favoritePlayback.value;
            final downloadableSongs =
                sortedFavorites.where((song) => song.isYoutube).toList();
            final canDownload = downloadableSongs.isNotEmpty && !kIsWeb;
            return ListView.builder(
              padding: const EdgeInsets.only(bottom: 120),
              itemCount: sortedFavorites.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FavoritesToolbar(
                          sortMode: _sortMode,
                          bulkMode: _bulkMode,
                          selectedCount: _selected.length,
                          continueState: continueState,
                          onSortChanged:
                              (mode) => setState(() => _sortMode = mode),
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
                        ),
                        if (_bulkMode && _selected.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Wrap(
                              spacing: 8,
                              children: [
                                FilledButton.tonalIcon(
                                  onPressed:
                                      () => _playSelected(sortedFavorites),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('Play selected'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => setState(_selected.clear),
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
      PlaySongRequested(favorites[index], favorites),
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Caching ${songs.length} liked songs one by one'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showFavoriteActions(BuildContext context, Song song) async {
    final action = await showModalBottomSheet<_FavoriteSongAction>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder:
          (context) => SafeArea(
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
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _FavoriteActionTile(
                  icon: Icons.favorite_rounded,
                  label: 'Unlike',
                  action: _FavoriteSongAction.unlike,
                ),
                _FavoriteActionTile(
                  icon: Icons.skip_next_rounded,
                  label: 'Play next',
                  action: _FavoriteSongAction.playNext,
                ),
                _FavoriteActionTile(
                  icon: Icons.queue_music_rounded,
                  label: 'Add to queue',
                  action: _FavoriteSongAction.addToQueue,
                ),
                _FavoriteActionTile(
                  icon: Icons.playlist_add_rounded,
                  label: 'Add to playlist',
                  action: _FavoriteSongAction.addToPlaylist,
                ),
                if (song.isYoutube && !kIsWeb)
                  _FavoriteActionTile(
                    icon:
                        song.cacheStatus == SongCacheStatus.cached
                            ? Icons.download_for_offline_rounded
                            : Icons.download_rounded,
                    label:
                        song.cacheStatus == SongCacheStatus.cached
                            ? 'Redownload'
                            : 'Download',
                    action:
                        song.cacheStatus == SongCacheStatus.cached
                            ? _FavoriteSongAction.redownload
                            : _FavoriteSongAction.download,
                  ),
              ],
            ),
          ),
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
        final downloads = context.read<SmartDownloadsBloc>();
        await downloads.dispatch(DownloadSongsRequested([song]));
        _showSnack(messenger, 'Downloading "${song.title}".');
      case _FavoriteSongAction.redownload:
        final downloads = context.read<SmartDownloadsBloc>();
        await downloads.dispatch(SongRedownloadRequested(song));
        _showSnack(messenger, 'Redownloading "${song.title}".');
    }
  }

  Future<void> _addToPlaylist(BuildContext context, Song song) async {
    final messenger = ScaffoldMessenger.of(context);
    final repository = context.read<PlaylistRepository>();
    final playlists =
        (await repository.getAll())
            .where((playlist) => !playlist.isSystem)
            .toList();
    if (!context.mounted) return;

    int? playlistId;
    if (playlists.isEmpty) {
      playlistId = await _createPlaylist(context);
    } else {
      playlistId = await _selectPlaylist(context, playlists);
    }
    if (playlistId == null || !context.mounted) return;

    await context.read<PlaylistsBloc>().dispatch(
      PlaylistSongAdded(playlistId, song),
    );
    _showSnack(messenger, 'Added "${song.title}" to playlist.');
  }

  Future<int?> _selectPlaylist(BuildContext context, List<Playlist> playlists) {
    return showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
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
                    final id = await _createPlaylist(context);
                    if (context.mounted) Navigator.of(context).pop(id);
                  },
                ),
              ],
            ),
          ),
    );
  }

  Future<int?> _createPlaylist(BuildContext context) async {
    final controller = TextEditingController();
    try {
      final name = await showDialog<String>(
        context: context,
        builder:
            (context) => AlertDialog(
              title: const Text('Create Playlist'),
              content: TextField(
                controller: controller,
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
      final playlistName = (name ?? '').trim();
      if (playlistName.isEmpty || !context.mounted) return null;
      return await context.read<PlaylistsBloc>().dispatch(
        PlaylistCreated(playlistName),
      );
    } finally {
      controller.dispose();
    }
  }

  void _showSnack(ScaffoldMessengerState messenger, String message) {
    messenger.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

class _FavoritesToolbar extends StatelessWidget {
  const _FavoritesToolbar({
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
    final colorScheme = Theme.of(context).colorScheme;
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
                child: Text(
                  'Favorites',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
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

class _PlaylistsTab extends StatelessWidget {
  const _PlaylistsTab();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      PlaylistsBloc,
      PlaylistsState,
      LoadState<List<Playlist>>
    >(
      selector: (state) => state.items,
      builder: (context, playlistsAsync) {
        return BlocSelector<
          LibraryBloc,
          LibraryState,
          LoadState<List<SmartPlaylist>>
        >(
          selector: (state) => state.smartPlaylists,
          builder: (context, smartPlaylistsAsync) {
            if (playlistsAsync.isLoading || smartPlaylistsAsync.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            final playlistError = playlistsAsync.error;
            if (playlistError != null) {
              return Center(
                child: Text('Failed to load playlists: $playlistError'),
              );
            }
            final smartError = smartPlaylistsAsync.error;
            if (smartError != null) {
              return Center(
                child: Text('Failed to load smart playlists: $smartError'),
              );
            }
            final playlists = playlistsAsync.value ?? const <Playlist>[];
            final smartPlaylists =
                smartPlaylistsAsync.value ?? const <SmartPlaylist>[];
            if (playlists.isEmpty && smartPlaylists.isEmpty) {
              return const _CenteredMessage(
                message: 'Create your first playlist.',
              );
            }
            return ListView(
              padding: const EdgeInsets.only(bottom: 120),
              children: [
                if (smartPlaylists.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Text(
                      'Smart Playlists',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ...smartPlaylists.map((playlist) {
                  return PlaylistCard(
                    title: playlist.title,
                    count: playlist.songs.length,
                    onTap: () => context.push('/smart-playlist/${playlist.id}'),
                  );
                }),
                if (playlists.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                    child: Text(
                      'Your Playlists',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ...playlists.map((playlist) {
                  return PlaylistCard(
                    title: playlist.name,
                    count: playlist.songIds.length,
                    onTap: () => context.push('/playlist/${playlist.id}'),
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.surfaceGlass.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.library_music_rounded,
                color: Theme.of(context).colorScheme.primary,
                size: 38,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
