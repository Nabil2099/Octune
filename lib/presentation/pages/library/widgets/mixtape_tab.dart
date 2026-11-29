import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/state/command_result.dart';
import '../../../../data/models/discovery.dart';
import '../../../../data/models/song.dart';
import '../../../../features/audio/application/player_bloc.dart';
import '../../../../features/audio/application/player_event.dart';
import '../../../../features/audio/application/player_state.dart';
import '../../../../features/discovery/application/discovery_bloc.dart';
import '../../../../features/discovery/application/discovery_event.dart';
import '../../../../features/discovery/application/discovery_state.dart';
import '../../../../features/history/application/history_bloc.dart';
import '../../../../features/history/application/history_state.dart';
import '../../../../features/library/application/library_bloc.dart';
import '../../../../features/library/application/library_event.dart';
import '../../../widgets/song_artwork.dart';
import 'playlists_tab.dart';

const _miniPlayerBottomClearance = 120.0;
const _cardPadding = EdgeInsets.all(14);
const _listPadding = EdgeInsets.fromLTRB(14, 12, 14, _miniPlayerBottomClearance);

enum _DiscoveryAction { why, playNext, addToQueue, notInterested }

class MixtapeTab extends StatelessWidget {
  const MixtapeTab({super.key});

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
          return const LibraryEmptyMessage(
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
                  return DiscoveryEmptyState(
                    seeds: youtubeSeeds,
                    onRefresh:
                        () => context.read<DiscoveryBloc>().add(
                          DiscoveryRefreshed(),
                        ),
                  );
                }

                return ListView(
                  padding: _listPadding,
                  children: [
                    CurrentVibeHeader(seeds: youtubeSeeds),
                    const SizedBox(height: 12),
                    DiscoveryControlsPanel(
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
                    DiscoveryModeChips(
                      selectedMode: selectedMode,
                      onModeSelected:
                          (mode) => context.read<DiscoveryBloc>().add(
                            DiscoveryRefreshed(mode: mode),
                          ),
                    ),
                    const SizedBox(height: 16),
                    ...response.sections.map((section) {
                      final queue =
                          section.items.map((item) => item.song).toList();
                      return DiscoverySectionView(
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

class DiscoveryModeChips extends StatelessWidget {
  const DiscoveryModeChips({
    super.key,
    required this.selectedMode,
    required this.onModeSelected,
  });

  final DiscoveryMode selectedMode;
  final ValueChanged<DiscoveryMode> onModeSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children:
            DiscoveryMode.values.map((mode) {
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
                  selected: selectedMode == mode,
                  onSelected: (selected) {
                    if (selected) onModeSelected(mode);
                  },
                ),
              );
            }).toList(),
      ),
    );
  }
}

class DiscoveryEmptyState extends StatelessWidget {
  const DiscoveryEmptyState({
    super.key,
    required this.seeds,
    required this.onRefresh,
  });

  final List<Song> seeds;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        14,
        28,
        14,
        _miniPlayerBottomClearance,
      ),
      children: [
        CurrentVibeHeader(seeds: seeds),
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

class CurrentVibeHeader extends StatelessWidget {
  const CurrentVibeHeader({super.key, required this.seeds});

  final List<Song> seeds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: _cardPadding,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Current Vibe', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Built from your last ${seeds.length} YouTube ${seeds.length == 1 ? 'song' : 'songs'}.',
            style: theme.textTheme.bodySmall,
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

class DiscoverySectionView extends StatelessWidget {
  const DiscoverySectionView({
    super.key,
    required this.section,
    required this.likedById,
    required this.onPlay,
  });

  final DiscoverySection section;
  final Map<String, bool> likedById;
  final ValueChanged<DiscoveryItem> onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(section.title, style: theme.textTheme.titleLarge),
          if (section.subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 8),
              child: Text(
                section.subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.66),
                ),
              ),
            )
          else
            const SizedBox(height: 8),
          ...section.items.map((item) {
            return DiscoveryTile(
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

class DiscoveryControlsPanel extends StatelessWidget {
  const DiscoveryControlsPanel({
    super.key,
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
    final colorScheme = Theme.of(context).colorScheme;
    final artists =
        suggestedArtists
            .where((artist) => artist.trim().isNotEmpty)
            .take(8)
            .toList();
    return Container(
      padding: _cardPadding,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        children: [
          TasteSlider(
            label: 'Fresh',
            trailingLabel: 'Familiar',
            value: 1 - controls.novelty,
            onChanged: (value) => onNoveltyChanged(1 - value),
          ),
          TasteSlider(
            label: 'Chill',
            trailingLabel: 'Energy',
            value: controls.energy,
            onChanged: onEnergyChanged,
          ),
          TasteSlider(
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

class TasteSlider extends StatelessWidget {
  const TasteSlider({
    super.key,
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

class DiscoveryTile extends StatelessWidget {
  const DiscoveryTile({
    super.key,
    required this.item,
    required this.isLiked,
    required this.onPlay,
  });

  final DiscoveryItem item;
  final bool isLiked;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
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
                        labelStyle: theme.textTheme.labelSmall,
                      );
                    }).toList(),
              ),
            ],
          ],
        ),
        trailing: _DiscoveryTileActions(item: item, isLiked: isLiked),
      ),
    );
  }
}

class _DiscoveryTileActions extends StatelessWidget {
  const _DiscoveryTileActions({required this.item, required this.isLiked});

  final DiscoveryItem item;
  final bool isLiked;

  Future<void> _markNotInterested(BuildContext context) async {
    final discoveryBloc = context.read<DiscoveryBloc>();
    await discoveryBloc.dispatch(
      DiscoveryFeedbackRequested(
        item.song,
        DiscoveryFeedbackAction.notInterested,
      ),
    );
    if (!context.mounted) return;
    discoveryBloc.add(DiscoveryRefreshed());
  }

  @override
  Widget build(BuildContext context) {
    final song = item.song;
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: () async {
            final discoveryBloc = context.read<DiscoveryBloc>();
            final libraryBloc = context.read<LibraryBloc>();
            await discoveryBloc.dispatch(
              DiscoveryFeedbackRequested(song, DiscoveryFeedbackAction.like),
            );
            if (!song.isFavorite && context.mounted) {
              await libraryBloc.dispatch(FavoriteToggled(song));
            }
          },
          icon: Icon(
            isLiked ? Icons.thumb_up_rounded : Icons.thumb_up_alt_outlined,
          ),
          color: isLiked ? colorScheme.primary : null,
          tooltip: isLiked ? 'Liked for Discovery' : 'Like',
        ),
        IconButton(
          onPressed: () => _markNotInterested(context),
          icon: const Icon(Icons.thumb_down_alt_outlined),
          tooltip: 'Not interested',
        ),
        PopupMenuButton<_DiscoveryAction>(
          tooltip: 'Discovery actions',
          onSelected: (action) async {
            switch (action) {
              case _DiscoveryAction.why:
                showDiscoveryReasonSheet(context, item);
              case _DiscoveryAction.playNext:
                await context.read<PlayerBloc>().dispatch(
                  QueuePlayNextRequested(song),
                );
              case _DiscoveryAction.addToQueue:
                await context.read<PlayerBloc>().dispatch(
                  QueueAddRequested(song),
                );
              case _DiscoveryAction.notInterested:
                await _markNotInterested(context);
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
    );
  }
}

void showDiscoveryReasonSheet(BuildContext context, DiscoveryItem item) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => DiscoveryReasonSheet(item: item),
  );
}

class DiscoveryReasonSheet extends StatelessWidget {
  const DiscoveryReasonSheet({super.key, required this.item});

  final DiscoveryItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final song = item.song;
    final explanation = item.explanation.entries.toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(song.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(song.artist, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 14),
            Text(item.reason),
            if (item.badges.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children:
                    item.badges.map((badge) => Chip(label: Text(badge))).toList(),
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
  }
}
