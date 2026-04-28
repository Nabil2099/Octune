enum SongSource { local, youtube }

enum SongCacheStatus { none, queued, downloading, cached, failed, missing }

class Song {
  final String id; // local: file path hash | YT: videoId
  final String title;
  final String artist;
  final String album;
  final Duration duration;
  final SongSource source;

  // Local only
  final String? localPath;

  // YouTube only
  final String? youtubeId; // e.g. "dQw4w9WgXcQ"
  final String? thumbnailUrl; // YouTube thumbnail URL

  // Shared
  final String? artworkPath; // local cached artwork
  final bool isFavorite;
  final int playCount;
  final String? cachedAudioPath;
  final SongCacheStatus cacheStatus;
  final int? lastVerifiedAt;

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.source,
    this.localPath,
    this.youtubeId,
    this.thumbnailUrl,
    this.artworkPath,
    this.isFavorite = false,
    this.playCount = 0,
    this.cachedAudioPath,
    this.cacheStatus = SongCacheStatus.none,
    this.lastVerifiedAt,
  });

  bool get isLocal => source == SongSource.local;
  bool get isYoutube => source == SongSource.youtube;
  bool get isCached => cacheStatus == SongCacheStatus.cached;
}
