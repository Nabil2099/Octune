class MixtapeFeedbackEntity {
  MixtapeFeedbackEntity({
    required this.youtubeId,
    this.title,
    this.artist,
    this.album,
    this.liked = false,
    this.skippedCount = 0,
    this.lastSkippedAt,
    this.lastLikedAt,
    required this.updatedAt,
  });

  final String youtubeId;
  String? title;
  String? artist;
  String? album;
  bool liked;
  int skippedCount;
  int? lastSkippedAt;
  int? lastLikedAt;
  int updatedAt;

  Map<String, Object?> toMap() {
    return {
      'title': title,
      'artist': artist,
      'album': album,
      'liked': liked,
      'skippedCount': skippedCount,
      'lastSkippedAt': lastSkippedAt,
      'lastLikedAt': lastLikedAt,
      'updatedAt': updatedAt,
    };
  }

  factory MixtapeFeedbackEntity.fromMap(
    String youtubeId,
    Map<String, Object?> map,
  ) {
    return MixtapeFeedbackEntity(
      youtubeId: youtubeId,
      title: map['title'] as String?,
      artist: map['artist'] as String?,
      album: map['album'] as String?,
      liked: map['liked'] as bool? ?? false,
      skippedCount: map['skippedCount'] as int? ?? 0,
      lastSkippedAt: map['lastSkippedAt'] as int?,
      lastLikedAt: map['lastLikedAt'] as int?,
      updatedAt: map['updatedAt'] as int? ?? 0,
    );
  }
}
