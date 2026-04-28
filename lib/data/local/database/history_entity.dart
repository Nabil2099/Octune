class HistoryEntity {
  HistoryEntity({
    required this.id,
    required this.playedAt,
    this.localSongId,
    this.youtubeId,
    this.title,
    this.artist,
    this.thumbnailUrl,
    this.duration,
  });

  final int id;
  int playedAt;
  int? localSongId;
  String? youtubeId;
  String? title;
  String? artist;
  String? thumbnailUrl;
  int? duration;

  Map<String, Object?> toMap() {
    return {
      'playedAt': playedAt,
      'localSongId': localSongId,
      'youtubeId': youtubeId,
      'title': title,
      'artist': artist,
      'thumbnailUrl': thumbnailUrl,
      'duration': duration,
    };
  }

  factory HistoryEntity.fromMap(int id, Map<String, Object?> map) {
    return HistoryEntity(
      id: id,
      playedAt: map['playedAt'] as int? ?? 0,
      localSongId: map['localSongId'] as int?,
      youtubeId: map['youtubeId'] as String?,
      title: map['title'] as String?,
      artist: map['artist'] as String?,
      thumbnailUrl: map['thumbnailUrl'] as String?,
      duration: map['duration'] as int?,
    );
  }
}
