import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/state/command_result.dart';
import '../../data/models/song.dart';
import '../../features/audio/application/player_bloc.dart';
import '../../features/audio/application/player_event.dart';
import '../../features/audio/application/player_state.dart';
import '../../features/audio/domain/entities/octune_track.dart';
import 'track_radio_sheet.dart';

class QueuePanel extends StatelessWidget {
  const QueuePanel({super.key, this.expanded = false});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen:
          (previous, current) =>
              previous.queue.playQueue != current.queue.playQueue ||
              previous.queue.currentIndex != current.queue.currentIndex ||
              previous.song != current.song ||
              previous.isLoadingStream != current.isLoadingStream ||
              previous.isShuffled != current.isShuffled,
      builder: (context, nowPlaying) {
        final items = nowPlaying.queue.playQueue;
        final currentQueueIndex = nowPlaying.queue.currentIndex;

        if (items.isEmpty) return const SizedBox.shrink();

        final currentIndex =
            currentQueueIndex >= 0 && currentQueueIndex < items.length
                ? currentQueueIndex
                : items.indexWhere((item) => item.id == nowPlaying.song?.id);

        if (expanded) {
          return _ExpandedQueuePanel(
            items: items,
            currentIndex: currentIndex,
            currentSong: nowPlaying.song,
            isLoadingStream: nowPlaying.isLoadingStream,
            isShuffled: nowPlaying.isShuffled,
          );
        }

        return ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 4),
          title: _QueueTitle(items: items, currentIndex: currentIndex),
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: _QueueList(
                items: items,
                currentIndex: currentIndex,
                isLoadingStream: nowPlaying.isLoadingStream,
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _QueueTitle extends StatelessWidget {
  const _QueueTitle({required this.items, required this.currentIndex});

  final List<OctuneTrack> items;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text('Queue'),
        const SizedBox(width: 8),
        Text(
          currentIndex == -1
              ? '${items.length}'
              : '${currentIndex + 1}/${items.length}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.62),
          ),
        ),
      ],
    );
  }
}

class _ExpandedQueuePanel extends StatelessWidget {
  const _ExpandedQueuePanel({
    required this.items,
    required this.currentIndex,
    required this.currentSong,
    required this.isLoadingStream,
    required this.isShuffled,
  });

  final List<OctuneTrack> items;
  final int currentIndex;
  final Song? currentSong;
  final bool isLoadingStream;
  final bool isShuffled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentItem =
        currentIndex >= 0 && currentIndex < items.length
            ? items[currentIndex]
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (currentItem != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.14),
              ),
            ),
            child: Row(
              children: [
                _QueueArtwork(url: currentItem.artworkUrl, size: 58),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentItem.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        currentItem.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.66),
                        ),
                      ),
                    ],
                  ),
                ),
                _QueueStatusIcon(isCurrent: true, isLoading: isLoadingStream),
              ],
            ),
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                'Up Next',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              currentIndex == -1
                  ? '${items.length} tracks'
                  : '${currentIndex + 1} of ${items.length}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.58),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton.tonalIcon(
            onPressed:
                isLoadingStream
                    ? null
                    : () => context.read<PlayerBloc>().add(
                      ToggleShuffleRequested(),
                    ),
            icon: const Icon(Icons.shuffle_rounded),
            label: Text(isShuffled ? 'Shuffle On' : 'Shuffle'),
          ),
        ),
        if (currentSong?.isYoutube ?? false) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  builder: (_) => TrackRadioSheet(song: currentSong!),
                );
              },
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('Extend queue with similar songs'),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: _QueueList(
            items: items,
            currentIndex: currentIndex,
            isLoadingStream: isLoadingStream,
            padding: const EdgeInsets.fromLTRB(0, 2, 0, 18),
          ),
        ),
      ],
    );
  }
}

class _QueueList extends StatelessWidget {
  const _QueueList({
    required this.items,
    required this.currentIndex,
    required this.isLoadingStream,
    required this.padding,
  });

  final List<OctuneTrack> items;
  final int currentIndex;
  final bool isLoadingStream;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      shrinkWrap: false,
      buildDefaultDragHandles: false,
      padding: padding,
      proxyDecorator: (child, index, animation) {
        return Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(12),
          color: Theme.of(context).colorScheme.surface,
          child: child,
        );
      },
      onReorderItem: (oldIndex, newIndex) async {
        await context.read<PlayerBloc>().dispatch(
          QueueMoveRequested(oldIndex, newIndex),
        );
      },
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isCurrent = currentIndex == index;
        final key = '${item.queueIdentity}-$index';
        return Dismissible(
          key: ValueKey(key),
          direction:
              isCurrent ? DismissDirection.none : DismissDirection.endToStart,
          background: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.only(right: 20),
                  child: Icon(Icons.delete_rounded, color: Colors.white),
                ),
              ),
            ),
          ),
          onDismissed: (_) async {
            await context.read<PlayerBloc>().dispatch(
              QueueRemoveRequested(index),
            );
          },
          child: _QueueTile(
            item: item,
            index: index,
            isCurrent: isCurrent,
            isLoading: isCurrent && isLoadingStream,
            onTap:
                isCurrent
                    ? null
                    : () {
                      context.read<PlayerBloc>().add(
                        SkipToTrackRequested(index),
                      );
                    },
          ),
        );
      },
    );
  }
}

class _QueueTile extends StatelessWidget {
  const _QueueTile({
    required this.item,
    required this.index,
    required this.isCurrent,
    required this.isLoading,
    required this.onTap,
  });

  final OctuneTrack item;
  final int index;
  final bool isCurrent;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final cacheStatus = item.cacheStatus;
    final surface =
        isCurrent
            ? colorScheme.primary.withValues(alpha: 0.10)
            : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: Row(
              children: [
                _QueueArtwork(url: item.artworkUrl),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.copyWith(
                                fontWeight:
                                    isCurrent
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (cacheStatus == SongCacheStatus.cached)
                            Icon(
                              Icons.offline_pin_rounded,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isLoading ? 'Loading stream...' : item.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.62),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _QueueStatusIcon(isCurrent: isCurrent, isLoading: isLoading),
                ReorderableDragStartListener(
                  index: index,
                  child: Tooltip(
                    message: 'Move in queue',
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Icon(
                        Icons.drag_handle_rounded,
                        color: colorScheme.onSurface.withValues(alpha: 0.54),
                      ),
                    ),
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

class _QueueArtwork extends StatelessWidget {
  const _QueueArtwork({required this.url, this.size = 42});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: Container(
        width: size,
        height: size,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child:
            url != null && url!.startsWith('http')
                ? CachedNetworkImage(
                  imageUrl: url!,
                  fit: BoxFit.cover,
                  fadeInDuration: Duration.zero,
                  fadeOutDuration: Duration.zero,
                  errorWidget:
                      (_, _, _) => Icon(
                        Icons.music_note_rounded,
                        size: 20,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.58),
                      ),
                )
                : Icon(
                  Icons.music_note_rounded,
                  size: 20,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.58),
                ),
      ),
    );
  }
}

class _QueueStatusIcon extends StatelessWidget {
  const _QueueStatusIcon({required this.isCurrent, required this.isLoading});

  final bool isCurrent;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    if (!isCurrent) {
      return const SizedBox(width: 24);
    }

    if (isLoading) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    return Icon(
      Icons.graphic_eq_rounded,
      size: 20,
      color: Theme.of(context).colorScheme.primary,
    );
  }
}
