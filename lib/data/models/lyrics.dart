import 'song.dart';

enum LyricsStatus { synced, plain, notFound }

enum LyricsSource { youtube, local }

class SyncedLyricLine {
  const SyncedLyricLine({
    required this.startMs,
    required this.text,
    this.endMs,
  });

  final int startMs;
  final int? endMs;
  final String text;

  Map<String, Object?> toMap() {
    return {'startMs': startMs, 'endMs': endMs, 'text': text};
  }

  factory SyncedLyricLine.fromMap(Map<String, Object?> map) {
    return SyncedLyricLine(
      startMs: map['startMs'] as int? ?? map['start_ms'] as int? ?? 0,
      endMs: map['endMs'] as int? ?? map['end_ms'] as int?,
      text: map['text'] as String? ?? '',
    );
  }
}

class LyricsEntry {
  const LyricsEntry({
    required this.songId,
    required this.source,
    required this.status,
    required this.fetchedAt,
    required this.expiresAt,
    this.lyricsText,
    this.syncedLines = const [],
    this.provider,
    this.language,
    this.hash,
  });

  final String songId;
  final LyricsSource source;
  final LyricsStatus status;
  final String? lyricsText;
  final List<SyncedLyricLine> syncedLines;
  final String? provider;
  final String? language;
  final int fetchedAt;
  final int? expiresAt;
  final String? hash;

  bool get hasLyrics =>
      status != LyricsStatus.notFound &&
      ((lyricsText?.trim().isNotEmpty ?? false) || syncedLines.isNotEmpty);

  bool get isStale {
    final expires = expiresAt;
    return expires != null && expires <= DateTime.now().millisecondsSinceEpoch;
  }

  Map<String, Object?> toMap() {
    return {
      'songId': songId,
      'source': source.name,
      'status': status.name,
      'lyricsText': lyricsText,
      'syncedLines': syncedLines.map((line) => line.toMap()).toList(),
      'provider': provider,
      'language': language,
      'fetchedAt': fetchedAt,
      'expiresAt': expiresAt,
      'hash': hash,
    };
  }

  factory LyricsEntry.fromMap(Map<String, Object?> map) {
    final rawLines = map['syncedLines'];
    return LyricsEntry(
      songId: map['songId'] as String? ?? '',
      source: LyricsSource.values.firstWhere(
        (source) => source.name == map['source'],
        orElse: () => LyricsSource.local,
      ),
      status: LyricsStatus.values.firstWhere(
        (status) => status.name == map['status'],
        orElse: () => LyricsStatus.notFound,
      ),
      lyricsText: map['lyricsText'] as String?,
      syncedLines:
          rawLines is List
              ? rawLines
                  .whereType<Map>()
                  .map(
                    (line) =>
                        SyncedLyricLine.fromMap(line.cast<String, Object?>()),
                  )
                  .toList()
              : const [],
      provider: map['provider'] as String?,
      language: map['language'] as String?,
      fetchedAt: map['fetchedAt'] as int? ?? 0,
      expiresAt: map['expiresAt'] as int?,
      hash: map['hash'] as String?,
    );
  }
}

class LyricsRequest {
  const LyricsRequest({
    required this.songId,
    required this.source,
    required this.title,
    required this.artist,
    required this.album,
    required this.durationSeconds,
  });

  final String songId;
  final LyricsSource source;
  final String title;
  final String artist;
  final String album;
  final int durationSeconds;

  factory LyricsRequest.fromSong(Song song) {
    final songId =
        song.isYoutube
            ? (song.youtubeId ?? song.id)
            : song.localPath?.isNotEmpty == true
            ? song.localPath!
            : song.id;
    return LyricsRequest(
      songId: songId,
      source: song.isYoutube ? LyricsSource.youtube : LyricsSource.local,
      title: song.title,
      artist: song.artist,
      album: song.album,
      durationSeconds: song.duration.inSeconds,
    );
  }

  String get cacheKey => '${source.name}:$songId';

  @override
  bool operator ==(Object other) {
    return other is LyricsRequest &&
        other.songId == songId &&
        other.source == source &&
        other.title == title &&
        other.artist == artist &&
        other.album == album &&
        other.durationSeconds == durationSeconds;
  }

  @override
  int get hashCode =>
      Object.hash(songId, source, title, artist, album, durationSeconds);
}

int lyricLineIndexForPosition(List<SyncedLyricLine> lines, Duration position) {
  if (lines.isEmpty) return -1;
  final positionMs = position.inMilliseconds;
  var low = 0;
  var high = lines.length - 1;
  var candidate = -1;

  while (low <= high) {
    final mid = (low + high) >> 1;
    if (lines[mid].startMs <= positionMs) {
      candidate = mid;
      low = mid + 1;
    } else {
      high = mid - 1;
    }
  }

  if (candidate == -1) return -1;
  final endMs = lines[candidate].endMs;
  if (endMs != null && positionMs >= endMs && candidate + 1 < lines.length) {
    return candidate + 1;
  }
  return candidate;
}
