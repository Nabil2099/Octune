import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/state/command_result.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/discovery.dart';
import '../../data/models/song.dart';
import '../../features/audio/application/player_bloc.dart';
import '../../features/audio/application/player_event.dart';
import '../../features/audio/application/player_state.dart';
import '../../features/discovery/application/discovery_bloc.dart';
import '../../features/discovery/application/discovery_event.dart';
import '../../features/discovery/application/discovery_state.dart';
import '../widgets/song_artwork.dart';

class TrackRadioSheet extends StatefulWidget {
  const TrackRadioSheet({super.key, required this.song});

  final Song song;

  @override
  State<TrackRadioSheet> createState() => _TrackRadioSheetState();
}

class _TrackRadioSheetState extends State<TrackRadioSheet> {
  bool _addingAll = false;

  @override
  void initState() {
    super.initState();
    context.read<DiscoveryBloc>().add(TrackRadioRequested(widget.song));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DiscoveryBloc, DiscoveryState>(
      buildWhen:
          (previous, current) =>
              previous.radio != current.radio ||
              previous.feedback != current.feedback,
      builder: (context, state) {
        final radio = state.radioFor(widget.song.youtubeId ?? widget.song.id);
        final feedback = state.feedback.value ?? const [];
        final likedById = {
          for (final item in feedback) item.youtubeId: item.liked,
        };

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.26),
                      ),
                    ),
                  ),
                  Text(
                    'More Like This',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.68),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: radio.when(
                      loading:
                          () =>
                              const Center(child: CircularProgressIndicator()),
                      error:
                          (error, _) => Center(
                            child: Text('Could not build track radio: $error'),
                          ),
                      data: (response) {
                        final items =
                            response.sections
                                .expand((section) => section.items)
                                .toList();
                        if (items.isEmpty) {
                          return const Center(
                            child: Text('No similar YouTube songs found yet.'),
                          );
                        }
                        final queue = items.map((item) => item.song).toList();
                        return Column(
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed:
                                    _addingAll
                                        ? null
                                        : () => _addAllToQueue(queue),
                                icon:
                                    _addingAll
                                        ? const SizedBox.square(
                                          dimension: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                        : const Icon(Icons.queue_music_rounded),
                                label: Text(
                                  _addingAll ? 'Adding...' : 'Add all to queue',
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: ListView.builder(
                                itemCount: items.length,
                                itemBuilder: (context, index) {
                                  final item = items[index];
                                  return _TrackRadioTile(
                                    item: item,
                                    isLiked:
                                        likedById[item.song.youtubeId ??
                                            item.song.id] ??
                                        false,
                                    onPlay: () {
                                      context.read<PlayerBloc>().add(
                                        PlaySongRequested(
                                          item.song,
                                          queue,
                                          origin: PlaybackOrigin.mixtape,
                                        ),
                                      );
                                      Navigator.of(context).pop();
                                    },
                                  );
                                },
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
        );
      },
    );
  }

  Future<void> _addAllToQueue(List<Song> songs) async {
    if (_addingAll) return;
    setState(() => _addingAll = true);
    try {
      final result = await context.read<PlayerBloc>().dispatch(
        QueueAppendRequested(songs),
      );
      if (!mounted) return;

      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Added ${result.added} songs'
            '${result.skippedDuplicates > 0 ? ', skipped ${result.skippedDuplicates} duplicates' : ''}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _addingAll = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not add recommendations: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _TrackRadioTile extends StatelessWidget {
  const _TrackRadioTile({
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
      child: ListTile(
        onTap: onPlay,
        leading: SongArtwork(
          imageUrl: song.thumbnailUrl,
          isYoutube: true,
          size: 48,
          borderRadius: 10,
        ),
        title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(song.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              item.reason,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: AppColors.raspberry),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed:
                  () => context.read<DiscoveryBloc>().dispatch(
                    DiscoveryFeedbackRequested(
                      song,
                      DiscoveryFeedbackAction.toggleLike,
                    ),
                  ),
              icon: Icon(
                isLiked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
              ),
              color: isLiked ? Theme.of(context).colorScheme.primary : null,
              tooltip: 'Like for Discovery',
            ),
            PopupMenuButton<_TrackRadioAction>(
              onSelected: (action) async {
                switch (action) {
                  case _TrackRadioAction.playNext:
                    await context.read<PlayerBloc>().dispatch(
                      QueuePlayNextRequested(song),
                    );
                  case _TrackRadioAction.addToQueue:
                    await context.read<PlayerBloc>().dispatch(
                      QueueAddRequested(song),
                    );
                  case _TrackRadioAction.notInterested:
                    await context.read<DiscoveryBloc>().dispatch(
                      DiscoveryFeedbackRequested(
                        song,
                        DiscoveryFeedbackAction.notInterested,
                      ),
                    );
                }
              },
              itemBuilder:
                  (context) => const [
                    PopupMenuItem(
                      value: _TrackRadioAction.playNext,
                      child: Text('Play next'),
                    ),
                    PopupMenuItem(
                      value: _TrackRadioAction.addToQueue,
                      child: Text('Add to queue'),
                    ),
                    PopupMenuItem(
                      value: _TrackRadioAction.notInterested,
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

enum _TrackRadioAction { playNext, addToQueue, notInterested }
