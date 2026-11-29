import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../data/local/database/song_entity.dart';
import '../../../../data/models/song.dart';
import '../../../../features/audio/application/player_bloc.dart';
import '../../../../features/audio/application/player_event.dart';
import '../../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../../features/downloads/application/smart_downloads_state.dart';
import '../../../../services/cache/youtube_cache_service.dart';
import '../../../widgets/song_artwork.dart';

const _tileMargin = EdgeInsets.symmetric(horizontal: 12, vertical: 5);
const _tileRadius = 16.0;

class RemoveSongBackground extends StatelessWidget {
  const RemoveSongBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      margin: _tileMargin,
      padding: const EdgeInsets.only(right: 18),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(_tileRadius),
      ),
      child: Icon(Icons.delete_outline_rounded, color: colorScheme.onPrimary),
    );
  }
}

class PlaylistSongTile extends StatelessWidget {
  const PlaylistSongTile({
    super.key,
    required this.songEntity,
    required this.song,
    required this.queue,
    this.surfaceId,
    this.showDragHandle = false,
  });

  final SongEntity songEntity;
  final Song song;
  final List<Song> queue;
  final String? surfaceId;
  final bool showDragHandle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: _tileMargin,
      child: Material(
        color: AppColors.surfaceGlass.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(_tileRadius),
        clipBehavior: Clip.antiAlias,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_tileRadius),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: WaterFillingThumbnail(song: songEntity, size: 48),
            title: Text(
              song.title,
              style: theme.textTheme.labelLarge?.copyWith(fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                song.artist,
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            trailing:
                showDragHandle
                    ? const Icon(
                      Icons.drag_handle_rounded,
                      color: AppColors.textMuted,
                      size: 20,
                    )
                    : null,
            onTap: () {
              context.read<PlayerBloc>().add(
                PlaySongRequested(song, queue, surfaceId: surfaceId),
              );
            },
          ),
        ),
      ),
    );
  }
}

class WaterFillingThumbnail extends StatelessWidget {
  const WaterFillingThumbnail({
    super.key,
    required this.song,
    required this.size,
  });

  final SongEntity song;
  final double size;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      SmartDownloadsBloc,
      SmartDownloadsState,
      YoutubeDownloadState?
    >(
      selector: (state) => state.progress.value,
      builder: (context, downloadState) {
        final isDownloadingThis =
            downloadState != null &&
            downloadState.isActive &&
            downloadState.activeTitle == song.title;

        final status = song.cacheStatus;
        final isCached = status == SongCacheStatus.cached;
        final isQueued = status == SongCacheStatus.queued;
        final fillRatio = switch (status) {
          SongCacheStatus.cached => 1.0,
          SongCacheStatus.downloading =>
            isDownloadingThis ? downloadState.activeProgress : 0.15,
          SongCacheStatus.queued => 0.05,
          _ => 0.0,
        };

        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  (isDownloadingThis || isQueued)
                      ? AppColors.biolumCyan.withValues(alpha: 0.5)
                      : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Stack(
              children: [
                Positioned.fill(
                  child: SongArtwork(
                    imageUrl: song.thumbnailUrl,
                    isYoutube: song.isYoutube,
                    size: size,
                  ),
                ),
                if (fillRatio > 0)
                  _WaterFillOverlay(
                    height: size * fillRatio,
                    isDownloading: isDownloadingThis,
                  ),
                if (isCached) const _CachedCheckBadge(),
                if (isQueued)
                  const Positioned(
                    right: 4,
                    bottom: 4,
                    child: Icon(
                      Icons.hourglass_bottom_rounded,
                      size: 10,
                      color: AppColors.biolumAqua,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WaterFillOverlay extends StatelessWidget {
  const _WaterFillOverlay({required this.height, required this.isDownloading});

  final double height;
  final bool isDownloading;

  @override
  Widget build(BuildContext context) {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      left: 0,
      right: 0,
      bottom: 0,
      height: height,
      child: Container(
        color: AppColors.biolumAqua.withValues(alpha: 0.36),
        child:
            isDownloading
                ? const LinearProgressIndicator(
                  minHeight: 1.5,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.biolumCyan,
                  ),
                )
                : null,
      ),
    );
  }
}

class _CachedCheckBadge extends StatelessWidget {
  const _CachedCheckBadge();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 4,
      bottom: 4,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 600),
        curve: Curves.elasticOut,
        builder: (context, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            color: AppColors.biolumCyan,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check, size: 8, color: AppColors.black),
        ),
      ),
    );
  }
}
