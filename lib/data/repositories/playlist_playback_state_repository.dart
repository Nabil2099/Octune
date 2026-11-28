import 'package:sembast/sembast.dart';

import '../local/database/app_database.dart';
import '../models/song.dart';

class PlaylistPlaybackStateRepository {
  const PlaylistPlaybackStateRepository(this._database);

  final Database _database;

  Future<PlaylistPlaybackState?> get(String surfaceId) async {
    final raw = await AppDatabase.settingsStore
        .record(_key(surfaceId))
        .get(_database);
    if (raw == null) return null;
    return PlaylistPlaybackState.fromMap(raw);
  }

  Stream<PlaylistPlaybackState?> watch(String surfaceId) async* {
    yield* AppDatabase.settingsStore
        .record(_key(surfaceId))
        .onSnapshot(_database)
        .map(
          (snapshot) =>
              snapshot == null
                  ? null
                  : PlaylistPlaybackState.fromMap(snapshot.value),
        );
  }

  Future<void> save({
    required String surfaceId,
    required Song song,
    Duration position = Duration.zero,
  }) async {
    final state = PlaylistPlaybackState(
      surfaceId: surfaceId,
      songIdentity: song.youtubeId ?? song.localPath ?? song.id,
      title: song.title,
      artist: song.artist,
      positionMs: position.inMilliseconds,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await AppDatabase.settingsStore
        .record(_key(surfaceId))
        .put(_database, state.toMap());
  }

  String _key(String surfaceId) => 'playlist_playback_state:$surfaceId';
}

class PlaylistPlaybackState {
  const PlaylistPlaybackState({
    required this.surfaceId,
    required this.songIdentity,
    required this.title,
    required this.artist,
    required this.positionMs,
    required this.updatedAt,
  });

  final String surfaceId;
  final String songIdentity;
  final String title;
  final String artist;
  final int positionMs;
  final int updatedAt;

  Map<String, Object?> toMap() {
    return {
      'surfaceId': surfaceId,
      'songIdentity': songIdentity,
      'title': title,
      'artist': artist,
      'positionMs': positionMs,
      'updatedAt': updatedAt,
    };
  }

  factory PlaylistPlaybackState.fromMap(Map<String, Object?> map) {
    return PlaylistPlaybackState(
      surfaceId: map['surfaceId'] as String? ?? '',
      songIdentity: map['songIdentity'] as String? ?? '',
      title: map['title'] as String? ?? 'Unknown title',
      artist: map['artist'] as String? ?? 'Unknown artist',
      positionMs: map['positionMs'] as int? ?? 0,
      updatedAt: map['updatedAt'] as int? ?? 0,
    );
  }
}
