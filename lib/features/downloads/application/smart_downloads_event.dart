import '../../../core/state/command_result.dart';
import '../../../data/models/song.dart';

sealed class SmartDownloadsEvent {
  const SmartDownloadsEvent();
}

final class SmartDownloadsStarted extends SmartDownloadsEvent {
  const SmartDownloadsStarted();
}

final class CacheStatsRequested extends SmartDownloadsEvent {
  const CacheStatsRequested();
}

sealed class SmartDownloadAction implements SmartDownloadsEvent {
  const SmartDownloadAction();
}

final class AutoCacheFavoritesChanged extends SmartDownloadAction {
  const AutoCacheFavoritesChanged(this.value);
  final bool value;
}

final class AutoCacheRecentlyPlayedChanged extends SmartDownloadAction {
  const AutoCacheRecentlyPlayedChanged(this.value);
  final bool value;
}

final class CacheFavorite extends SmartDownloadAction {
  const CacheFavorite(this.song, this.isFavorite);
  final Song song;
  final bool isFavorite;
}

final class CacheRecentlyPlayed extends SmartDownloadAction {
  const CacheRecentlyPlayed(this.song);
  final Song song;
}

sealed class CacheCommand extends CommandResult<void>
    implements SmartDownloadsEvent {}

final class DownloadSongsRequested extends CacheCommand {
  DownloadSongsRequested(List<Song> songs, {this.sourceName})
    : songs = List.unmodifiable(songs);
  final List<Song> songs;
  final String? sourceName;
}

final class CachedSongRemovalRequested extends CacheCommand {
  CachedSongRemovalRequested(this.song);
  final Song song;
}

final class CachedSongsRemovalRequested extends CacheCommand {
  CachedSongsRemovalRequested(List<Song> songs)
    : songs = List.unmodifiable(songs);
  final List<Song> songs;
}

final class CacheLimitChanged extends CacheCommand {
  CacheLimitChanged(this.bytes);
  final int bytes;
}

final class CacheCleanupRequested extends CacheCommand {}

final class CachePurgeRequested extends CacheCommand {}

final class SongRedownloadRequested extends CacheCommand {
  SongRedownloadRequested(this.song);
  final Song song;
}
