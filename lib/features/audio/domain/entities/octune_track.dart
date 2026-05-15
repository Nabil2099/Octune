import '../../../../data/models/song.dart';

const _ytHeaders = {
  'User-Agent':
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
};

class OctuneTrack {
  const OctuneTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.source,
    required this.duration,
    this.audioUrl,
    this.artworkUrl,
    this.localPath,
    this.youtubeId,
    this.cachedAudioPath,
    this.cacheStatus = SongCacheStatus.none,
    this.isFavorite = false,
    this.playCount = 0,
    this.lastVerifiedAt,
    this.httpHeaders = const {},
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final SongSource source;
  final Duration duration;
  final String? audioUrl;
  final String? artworkUrl;
  final String? localPath;
  final String? youtubeId;
  final String? cachedAudioPath;
  final SongCacheStatus cacheStatus;
  final bool isFavorite;
  final int playCount;
  final int? lastVerifiedAt;
  final Map<String, String> httpHeaders;

  bool get isLocal => source == SongSource.local;
  bool get isYoutube => source == SongSource.youtube;
  bool get hasPlayableUrl => audioUrl != null && audioUrl!.isNotEmpty;

  String get queueIdentity {
    if (isYoutube) return 'youtube:${youtubeId ?? id}';
    return 'local:${localPath ?? id}';
  }

  OctuneTrack copyWith({
    String? id,
    String? title,
    String? artist,
    String? album,
    SongSource? source,
    Duration? duration,
    Object? audioUrl = _unchanged,
    Object? artworkUrl = _unchanged,
    Object? localPath = _unchanged,
    Object? youtubeId = _unchanged,
    Object? cachedAudioPath = _unchanged,
    SongCacheStatus? cacheStatus,
    bool? isFavorite,
    int? playCount,
    Object? lastVerifiedAt = _unchanged,
    Map<String, String>? httpHeaders,
  }) {
    return OctuneTrack(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      source: source ?? this.source,
      duration: duration ?? this.duration,
      audioUrl:
          identical(audioUrl, _unchanged) ? this.audioUrl : audioUrl as String?,
      artworkUrl:
          identical(artworkUrl, _unchanged)
              ? this.artworkUrl
              : artworkUrl as String?,
      localPath:
          identical(localPath, _unchanged)
              ? this.localPath
              : localPath as String?,
      youtubeId:
          identical(youtubeId, _unchanged)
              ? this.youtubeId
              : youtubeId as String?,
      cachedAudioPath:
          identical(cachedAudioPath, _unchanged)
              ? this.cachedAudioPath
              : cachedAudioPath as String?,
      cacheStatus: cacheStatus ?? this.cacheStatus,
      isFavorite: isFavorite ?? this.isFavorite,
      playCount: playCount ?? this.playCount,
      lastVerifiedAt:
          identical(lastVerifiedAt, _unchanged)
              ? this.lastVerifiedAt
              : lastVerifiedAt as int?,
      httpHeaders: httpHeaders ?? this.httpHeaders,
    );
  }

  Song toSong() {
    return Song(
      id: id,
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      source: source,
      localPath: localPath,
      youtubeId: youtubeId,
      thumbnailUrl: artworkUrl,
      artworkPath: isLocal ? artworkUrl : null,
      isFavorite: isFavorite,
      playCount: playCount,
      cachedAudioPath: cachedAudioPath,
      cacheStatus: cacheStatus,
      lastVerifiedAt: lastVerifiedAt,
    );
  }

  static OctuneTrack fromSong(Song song) {
    final localUrl =
        song.localPath != null ? Uri.file(song.localPath!).toString() : null;
    final cachedUrl =
        song.cachedAudioPath != null
            ? Uri.file(song.cachedAudioPath!).toString()
            : null;
    return OctuneTrack(
      id: song.id,
      title: song.title,
      artist: song.artist,
      album: song.album,
      duration: song.duration,
      source: song.source,
      audioUrl: song.isLocal ? localUrl : cachedUrl,
      artworkUrl: song.thumbnailUrl ?? song.artworkPath,
      localPath: song.localPath,
      youtubeId: song.youtubeId,
      cachedAudioPath: song.cachedAudioPath,
      cacheStatus: song.cacheStatus,
      isFavorite: song.isFavorite,
      playCount: song.playCount,
      lastVerifiedAt: song.lastVerifiedAt,
      httpHeaders: song.isYoutube ? _ytHeaders : const {},
    );
  }
}

const _unchanged = Object();
