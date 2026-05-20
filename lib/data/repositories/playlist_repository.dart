import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sembast/sembast.dart';

import '../local/database/app_database.dart';
import '../local/database/playlist_entity.dart';
import '../local/database/song_entity.dart';
import '../models/playlist.dart';
import '../models/song.dart';

part 'playlist_repository.g.dart';

class PlaylistWithSongs {
  const PlaylistWithSongs({required this.playlist, required this.songs});

  final Playlist playlist;
  final List<SongEntity> songs;
}

class PlaylistRepository {
  const PlaylistRepository();

  Future<List<Playlist>> getAll() async {
    final db = await AppDatabase.getInstance();
    final records = await AppDatabase.playlistsStore.find(
      db,
      finder: Finder(sortOrders: [SortOrder('dateCreated', false)]),
    );
    return records
        .map((record) => PlaylistEntity.fromMap(record.key, record.value))
        .map(_toModel)
        .toList();
  }

  Stream<List<Playlist>> watchAll() async* {
    final db = await AppDatabase.getInstance();
    yield* AppDatabase.playlistsStore
        .query(finder: Finder(sortOrders: [SortOrder('dateCreated', false)]))
        .onSnapshots(db)
        .map(
          (records) =>
              records
                  .map(
                    (record) =>
                        PlaylistEntity.fromMap(record.key, record.value),
                  )
                  .map(_toModel)
                  .toList(),
        );
  }

  Future<PlaylistWithSongs?> getById(int id) async {
    final db = await AppDatabase.getInstance();
    final raw = await AppDatabase.playlistsStore.record(id).get(db);
    if (raw == null) return null;

    final playlist = PlaylistEntity.fromMap(id, raw);
    final songs = <SongEntity>[];
    for (final songId in playlist.songIds) {
      final songRaw = await AppDatabase.songsStore.record(songId).get(db);
      if (songRaw != null) {
        songs.add(SongEntity.fromMap(songId, songRaw));
      }
    }

    return PlaylistWithSongs(playlist: _toModel(playlist), songs: songs);
  }

  Future<int> create(String name) async {
    final db = await AppDatabase.getInstance();
    final entity = PlaylistEntity(
      id: 0,
      name: name,
      dateCreated: DateTime.now().millisecondsSinceEpoch,
    );
    return AppDatabase.playlistsStore.add(db, entity.toMap());
  }

  Future<void> rename(int id, String name) async {
    final db = await AppDatabase.getInstance();
    final record = AppDatabase.playlistsStore.record(id);
    final raw = await record.get(db);
    if (raw == null) return;

    final entity = PlaylistEntity.fromMap(id, raw)..name = name;
    if (entity.isSystem) return;
    await record.put(db, entity.toMap());
  }

  Future<void> delete(int id) async {
    final db = await AppDatabase.getInstance();
    final raw = await AppDatabase.playlistsStore.record(id).get(db);
    if (raw == null || PlaylistEntity.fromMap(id, raw).isSystem) return;
    await AppDatabase.playlistsStore.record(id).delete(db);
  }

  Future<void> addSong(int playlistId, int songId) async {
    final db = await AppDatabase.getInstance();
    final song = await AppDatabase.songsStore.record(songId).get(db);
    if (song == null) return;
    await _mutatePlaylist(db, playlistId, (playlist) {
      if (!playlist.songIds.contains(songId)) {
        playlist.songIds.add(songId);
      }
    });
  }

  Future<void> addSongModel(
    int playlistId,
    Song song, {
    bool allowDuplicate = false,
  }) async {
    final db = await AppDatabase.getInstance();
    await db.transaction((txn) async {
      final playlistRecord = AppDatabase.playlistsStore.record(playlistId);
      final rawPlaylist = await playlistRecord.get(txn);
      if (rawPlaylist == null) return;

      final songEntity = await _findOrCreateEntity(txn, song);
      final playlist = PlaylistEntity.fromMap(playlistId, rawPlaylist);
      if (playlist.isSystem) return;
      if (allowDuplicate || !playlist.songIds.contains(songEntity.id)) {
        playlist.songIds.add(songEntity.id);
      }
      await playlistRecord.put(txn, playlist.toMap());
    });
  }

  Future<SongEntity> _findOrCreateEntity(Transaction txn, Song song) async {
    if (song.isLocal) {
      final id = int.tryParse(song.id);
      if (id != null) {
        final existing = await AppDatabase.songsStore.record(id).get(txn);
        if (existing != null) return SongEntity.fromMap(id, existing);
      }
    }

    if (song.youtubeId != null) {
      final records = await AppDatabase.songsStore.find(
        txn,
        finder: Finder(filter: Filter.equals('youtubeId', song.youtubeId)),
      );
      if (records.isNotEmpty) {
        final first = records.first;
        return SongEntity.fromMap(first.key, first.value);
      }
    }

    final songId = await AppDatabase.songsStore.add(
      txn,
      SongEntity(
        id: 0,
        title: song.title,
        artist: song.artist,
        album: song.album,
        path: song.localPath ?? '',
        duration: song.duration.inMilliseconds,
        dateAdded: DateTime.now().millisecondsSinceEpoch,
        youtubeId: song.youtubeId,
        thumbnailUrl: song.thumbnailUrl,
      ).toMap(),
    );
    final raw = await AppDatabase.songsStore.record(songId).get(txn);
    return SongEntity.fromMap(songId, raw!);
  }

  Future<void> removeSong(int playlistId, int songId) async {
    final db = await AppDatabase.getInstance();
    await _mutatePlaylist(db, playlistId, (playlist) {
      playlist.songIds.remove(songId);
    });
  }

  Future<void> reorderSongs(int playlistId, List<int> orderedSongIds) async {
    final db = await AppDatabase.getInstance();
    await _mutatePlaylist(db, playlistId, (playlist) {
      playlist.songIds = orderedSongIds;
    });
  }

  Future<void> _mutatePlaylist(
    Database db,
    int id,
    void Function(PlaylistEntity playlist) mutate,
  ) async {
    final record = AppDatabase.playlistsStore.record(id);
    final raw = await record.get(db);
    if (raw == null) return;

    final playlist = PlaylistEntity.fromMap(id, raw);
    if (playlist.isSystem) return;
    mutate(playlist);
    await record.put(db, playlist.toMap());
  }

  Playlist _toModel(PlaylistEntity entity) {
    return Playlist(
      id: entity.id,
      name: entity.name,
      dateCreated: DateTime.fromMillisecondsSinceEpoch(entity.dateCreated),
      imagePath: entity.imagePath,
      systemType: entity.systemType,
      songIds: entity.songIds,
    );
  }
}

@riverpod
PlaylistRepository playlistRepository(Ref ref) {
  return const PlaylistRepository();
}
