import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/state/command_result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../data/models/song.dart';
import '../../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../../features/downloads/application/smart_downloads_event.dart';
import '../../../../features/downloads/application/smart_downloads_state.dart';
import '../../../../services/cache/youtube_cache_service.dart';
import '../../../widgets/song_artwork.dart';

class PlaylistHeader extends StatelessWidget {
  const PlaylistHeader({
    super.key,
    required this.name,
    required this.songs,
    required this.downloadableSongs,
    required this.canDownload,
    required this.onPlayAll,
    required this.onShuffle,
    required this.onDownload,
  });

  final String name;
  final List<Song> songs;
  final List<Song> downloadableSongs;
  final bool canDownload;
  final VoidCallback? onPlayAll;
  final VoidCallback? onShuffle;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final youtubeCount = songs.where((song) => song.isYoutube).length;
    final localCount = songs.length - youtubeCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surfaceGlass.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PlaylistCoverPreview(songs: songs),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _playlistSubtitle(
                            songs.length,
                            localCount,
                            youtubeCount,
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (canDownload) ...[
                const SizedBox(height: 14),
                SyncToDeepCacheSwitch(
                  songs: downloadableSongs,
                  playlistName: name,
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onPlayAll,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Play all'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: onShuffle,
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('Shuffle'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onDownload,
                    icon: const Icon(Icons.download_rounded),
                    label: Text(kIsWeb ? 'Download unavailable' : 'Download'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _playlistSubtitle(int total, int local, int youtube) {
    if (total == 0) return 'No songs yet';
    final parts = [
      '$total ${total == 1 ? 'song' : 'songs'}',
      if (local > 0) '$local local',
      if (youtube > 0) '$youtube YouTube',
    ];
    return parts.join(' - ');
  }
}

class PlaylistCoverPreview extends StatelessWidget {
  const PlaylistCoverPreview({super.key, required this.songs});

  final List<Song> songs;

  @override
  Widget build(BuildContext context) {
    final previewSongs = songs.take(4).toList();
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: 84,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer.withValues(alpha: 0.7),
          ),
          child:
              previewSongs.isEmpty
                  ? const Icon(
                    Icons.queue_music_rounded,
                    color: AppColors.textMuted,
                    size: 34,
                  )
                  : GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                        ),
                    itemCount: previewSongs.length == 1 ? 1 : 4,
                    itemBuilder: (context, index) {
                      final song = previewSongs[index % previewSongs.length];
                      return SongArtwork(
                        imageUrl: song.thumbnailUrl,
                        isYoutube: song.isYoutube,
                        size: 42,
                      );
                    },
                  ),
        ),
      ),
    );
  }
}

class SyncToDeepCacheSwitch extends StatelessWidget {
  const SyncToDeepCacheSwitch({
    super.key,
    required this.songs,
    required this.playlistName,
  });

  final List<Song> songs;
  final String playlistName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocSelector<
      SmartDownloadsBloc,
      SmartDownloadsState,
      YoutubeDownloadState?
    >(
      selector: (state) => state.progress.value,
      builder: (context, downloadState) {
        final isSyncing =
            downloadState != null &&
            downloadState.isActive &&
            downloadState.sourceName == playlistName;

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sync Offline',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              value: isSyncing,
              activeTrackColor: AppColors.biolumCyan.withValues(alpha: 0.5),
              activeThumbColor: AppColors.biolumCyan,
              onChanged: (active) async {
                final messenger = ScaffoldMessenger.of(context);
                final downloads = context.read<SmartDownloadsBloc>();
                if (active) {
                  await downloads.dispatch(
                    DownloadSongsRequested(songs, sourceName: playlistName),
                  );
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('Offline sync queued for "$playlistName".'),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: theme.colorScheme.primary,
                    ),
                  );
                } else {
                  await downloads.dispatch(CachedSongsRemovalRequested(songs));
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Removed playlist offline sync cache.'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }
}
