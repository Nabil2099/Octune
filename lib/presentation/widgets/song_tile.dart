import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/song.dart';
import '../../providers/now_playing_provider.dart';
import 'song_artwork.dart';
import 'wave_indicator.dart';
import 'yt_badge.dart';

class SongTile extends ConsumerWidget {
  const SongTile({super.key, required this.song, this.onTap, this.trailing});

  final Song song;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(
      nowPlayingProvider.select(
        (state) => (songId: state.song?.id, isPlaying: state.isPlaying),
      ),
    );
    final isActive = playback.songId == song.id && playback.isPlaying;

    return ListTile(
      onTap: onTap,
      minVerticalPadding: 8,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: SongArtwork(
        imageUrl: song.thumbnailUrl,
        isYoutube: song.isYoutube,
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (song.isYoutube) const YtBadge(),
          if (song.isYoutube && song.cacheStatus != SongCacheStatus.none)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Icon(
                _cacheIcon(song.cacheStatus),
                size: 16,
                color: _cacheColor(context, song.cacheStatus),
              ),
            ),
        ],
      ),
      subtitle: Text(
        '${song.artist} • ${song.album}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing:
          trailing == null
              ? WaveIndicator(active: isActive)
              : Row(
                mainAxisSize: MainAxisSize.min,
                children: [WaveIndicator(active: isActive), trailing!],
              ),
    );
  }

  IconData _cacheIcon(SongCacheStatus status) {
    return switch (status) {
      SongCacheStatus.cached => Icons.offline_pin_rounded,
      SongCacheStatus.downloading => Icons.downloading_rounded,
      SongCacheStatus.queued => Icons.schedule_rounded,
      SongCacheStatus.failed => Icons.error_outline_rounded,
      SongCacheStatus.missing => Icons.cloud_off_rounded,
      SongCacheStatus.none => Icons.cloud_queue_rounded,
    };
  }

  Color _cacheColor(BuildContext context, SongCacheStatus status) {
    return switch (status) {
      SongCacheStatus.cached => Theme.of(context).colorScheme.primary,
      SongCacheStatus.failed ||
      SongCacheStatus.missing => Theme.of(context).colorScheme.error,
      _ => Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
    };
  }
}
