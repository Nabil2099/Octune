import '../../models/song.dart';

class SongEntity {
  SongEntity({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.path,
    required this.duration,
    required this.dateAdded,
    this.artworkPath,
    this.playCount = 0,
    this.isFavorite = false,
    this.youtubeId,
    this.thumbnailUrl,
    this.cachedAudioPath,
    this.cacheStatus = SongCacheStatus.none,
    this.lastVerifiedAt,
  });

  final int id;
  String title;
  String artist;
  String album;
  String path;
  int duration;
  int dateAdded;
  String? artworkPath;
  int playCount;
  bool isFavorite;
  String? youtubeId;
  String? thumbnailUrl;
  String? cachedAudioPath;
  SongCacheStatus cacheStatus;
  int? lastVerifiedAt;

  bool get isYoutube => youtubeId != null && youtubeId!.isNotEmpty;

  Map<String, Object?> toMap() {
    return {
      'title': title,
      'artist': artist,
      'album': album,
      'path': path,
      'duration': duration,
      'dateAdded': dateAdded,
      'artworkPath': artworkPath,
      'playCount': playCount,
      'isFavorite': isFavorite,
      'youtubeId': youtubeId,
      'thumbnailUrl': thumbnailUrl,
      'cachedAudioPath': cachedAudioPath,
      'cacheStatus': cacheStatus.name,
      'lastVerifiedAt': lastVerifiedAt,
    };
  }

  factory SongEntity.fromMap(int id, Map<String, Object?> map) {
    return SongEntity(
      id: id,
      title: map['title'] as String? ?? 'Unknown title',
      artist: map['artist'] as String? ?? 'Unknown artist',
      album: map['album'] as String? ?? 'Unknown album',
      path: map['path'] as String? ?? '',
      duration: map['duration'] as int? ?? 0,
      dateAdded: map['dateAdded'] as int? ?? 0,
      artworkPath: map['artworkPath'] as String?,
      playCount: map['playCount'] as int? ?? 0,
      isFavorite: map['isFavorite'] as bool? ?? false,
      youtubeId: map['youtubeId'] as String?,
      thumbnailUrl: map['thumbnailUrl'] as String?,
      cachedAudioPath: map['cachedAudioPath'] as String?,
      cacheStatus: SongCacheStatus.values.firstWhere(
        (status) => status.name == map['cacheStatus'],
        orElse: () => SongCacheStatus.none,
      ),
      lastVerifiedAt: map['lastVerifiedAt'] as int?,
    );
  }
}

extension SongEntityMapper on SongEntity {
  Song toSong() {
    return Song(
      id: isYoutube ? youtubeId! : id.toString(),
      title: title,
      artist: artist,
      album: album,
      duration: Duration(milliseconds: duration),
      source: isYoutube ? SongSource.youtube : SongSource.local,
      localPath: isYoutube ? null : path,
      youtubeId: youtubeId,
      thumbnailUrl: thumbnailUrl,
      artworkPath: artworkPath,
      isFavorite: isFavorite,
      playCount: playCount,
      cachedAudioPath: cachedAudioPath,
      cacheStatus: cacheStatus,
      lastVerifiedAt: lastVerifiedAt,
    );
  }
}
