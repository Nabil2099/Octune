import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/song.dart';
import '../../providers/queue_provider.dart';
import '../../providers/audio_provider.dart';
import '../../providers/now_playing_provider.dart';

class QueuePanel extends ConsumerWidget {
  const QueuePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueAsync = ref.watch(queueItemsProvider);
    final currentQueueIndex = ref.watch(currentQueueIndexProvider).value;
    final nowPlaying = ref.watch(nowPlayingProvider);

    return queueAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (items) {
        if (items.isEmpty) {
          return const SizedBox.shrink();
        }

        final currentIndex =
            currentQueueIndex != null &&
                    currentQueueIndex >= 0 &&
                    currentQueueIndex < items.length
                ? currentQueueIndex
                : items.indexWhere((item) => item.id == nowPlaying.song?.id);

        return ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 4),
          title: Row(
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
          ),
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                proxyDecorator: (child, index, animation) {
                  return Material(
                    elevation: 6,
                    borderRadius: BorderRadius.circular(10),
                    color: Theme.of(context).colorScheme.surface,
                    child: child,
                  );
                },
                onReorder: (oldIndex, newIndex) async {
                  final manager = await ref.read(
                    audioQueueManagerProvider.future,
                  );
                  await manager.moveQueueItem(oldIndex, newIndex);
                },
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isCurrent = currentIndex == index;
                  final isYoutube =
                      item.extras?['source'] == SongSource.youtube.name;
                  final key =
                      item.extras?['queueKey'] as String? ??
                      '${item.id}-$index';
                  return Dismissible(
                    key: ValueKey(key),
                    direction:
                        isCurrent
                            ? DismissDirection.none
                            : DismissDirection.endToStart,
                    background: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.error,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: EdgeInsets.only(right: 20),
                            child: Icon(
                              Icons.delete_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    onDismissed: (_) async {
                      final manager = await ref.read(
                        audioQueueManagerProvider.future,
                      );
                      await manager.removeQueueItem(index);
                    },
                    child: _QueueTile(
                      item: item,
                      index: index,
                      isCurrent: isCurrent,
                      isLoading: isCurrent && nowPlaying.isLoadingStream,
                      onTap:
                          isCurrent
                              ? null
                              : () {
                                ref
                                    .read(nowPlayingProvider.notifier)
                                    .skipToQueueIndex(
                                      index,
                                      nextSongId: item.id,
                                      isYoutube: isYoutube,
                                    );
                              },
                    ),
                  );
                },
              ),
            ),
          ],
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

  final MediaItem item;
  final int index;
  final bool isCurrent;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final cacheStatus = SongCacheStatus.values.firstWhere(
      (status) => status.name == item.extras?['cacheStatus'],
      orElse: () => SongCacheStatus.none,
    );
    final surface =
        isCurrent
            ? colorScheme.primary.withValues(alpha: 0.10)
            : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: Row(
              children: [
                _QueueArtwork(uri: item.artUri),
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
                        isLoading
                            ? 'Loading stream...'
                            : item.artist ?? 'Unknown artist',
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
  const _QueueArtwork({required this.uri});

  final Uri? uri;

  @override
  Widget build(BuildContext context) {
    final url = uri?.toString();
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: Container(
        width: 42,
        height: 42,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child:
            url != null && uri!.scheme.startsWith('http')
                ? Image.network(url, fit: BoxFit.cover)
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
