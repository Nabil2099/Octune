import 'package:on_audio_query/on_audio_query.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sembast/sembast.dart';

import '../local/database/app_database.dart';
import '../local/database/playlist_entity.dart';
import '../local/database/song_entity.dart';
import '../local/media_store/media_store_repo.dart';
import '../models/song.dart';

part 'song_repository.g.dart';

class SongRepository {
  SongRepository(this._db, this._mediaStoreRepo);

  final Database _db;
  final MediaStoreRepo _mediaStoreRepo;
  final _songsStore = AppDatabase.songsStore;

  Stream<List<SongEntity>> watchAllSongs() {
    return _songsStore
        .query(finder: Finder(sortOrders: [SortOrder('title')]))
        .onSnapshots(_db)
        .map(
          (records) =>
              records
                  .map((record) => SongEntity.fromMap(record.key, record.value))
                  .toList(),
        );
  }

  Stream<List<Song>> watchAllSongModels() {
    return watchAllSongs().map((entities) => entities.map(_toSong).toList());
  }

  Future<List<Song>> getAllSongs() async {
    final records = await _songsStore.find(
      _db,
      finder: Finder(sortOrders: [SortOrder('title')]),
    );
    return records
        .map((record) => SongEntity.fromMap(record.key, record.value))
        .map(_toSong)
        .toList();
  }

  Future<List<Song>> songsByAlbum(String album) async {
    final normalized = album.trim().toLowerCase();
    final records = await _songsStore.find(_db);
    return records
        .map((record) => SongEntity.fromMap(record.key, record.value))
        .where((song) => song.album.trim().toLowerCase() == normalized)
        .map(_toSong)
        .toList();
  }

  Future<List<Song>> songsByArtist(String artist) async {
    final normalized = artist.trim().toLowerCase();
    final records = await _songsStore.find(_db);
    return records
        .map((record) => SongEntity.fromMap(record.key, record.value))
        .where((song) => song.artist.trim().toLowerCase() == normalized)
        .map(_toSong)
        .toList();
  }

  Future<void> syncFromDevice() async {
    final hasPermission = await _mediaStoreRepo.requestPermission();
    if (!hasPermission) return;

    final deviceSongs = await _mediaStoreRepo.getLocalSongs();
    final existingRecords = await _songsStore.find(_db);
    final existingEntities =
        existingRecords
            .map((record) => SongEntity.fromMap(record.key, record.value))
            .toList();
    final existingLocalByPath = {
      for (final entity in existingEntities)
        if (!entity.isYoutube && entity.path.isNotEmpty) entity.path: entity,
    };

    final pathsToKeep = <String>{};
    final localSongIds = <int>[];

    await _db.transaction((txn) async {
      for (final deviceSong in deviceSongs) {
        final path = deviceSong.data;
        pathsToKeep.add(path);

        final existing = existingLocalByPath[path];
        final next = existing ?? _fromSongModel(0, deviceSong);
        next
          ..title = deviceSong.title
          ..artist = deviceSong.artist ?? 'Unknown Artist'
          ..album = deviceSong.album ?? 'Unknown Album'
          ..duration = deviceSong.duration ?? 0;

        if (existing == null) {
          final id = await _songsStore.add(txn, next.toMap());
          localSongIds.add(id);
        } else {
          await _songsStore.record(existing.id).put(txn, next.toMap());
          localSongIds.add(existing.id);
        }
      }

      final staleLocalIds =
          existingEntities
              .where(
                (entity) =>
                    !entity.isYoutube &&
                    entity.path.isNotEmpty &&
                    !pathsToKeep.contains(entity.path),
              )
              .map((entity) => entity.id)
              .toList();

      for (final id in staleLocalIds) {
        await _songsStore.record(id).delete(txn);
      }

      await _syncLocalSongsPlaylist(txn, localSongIds);
    });
  }

  Future<void> _syncLocalSongsPlaylist(
    Transaction txn,
    List<int> localSongIds,
  ) async {
    final existing = await AppDatabase.playlistsStore.findFirst(
      txn,
      finder: Finder(
        filter: Filter.equals(
          'systemType',
          PlaylistEntity.localSongsSystemType,
        ),
      ),
    );

    if (localSongIds.isEmpty) {
      if (existing != null) {
        await AppDatabase.playlistsStore.record(existing.key).delete(txn);
      }
      return;
    }

    if (existing != null) {
      final entity =
          PlaylistEntity.fromMap(existing.key, existing.value)
            ..name = 'Local Songs'
            ..systemType = PlaylistEntity.localSongsSystemType
            ..songIds = localSongIds;
      await AppDatabase.playlistsStore
          .record(existing.key)
          .put(txn, entity.toMap());
      return;
    }

    final entity = PlaylistEntity(
      id: 0,
      name: 'Local Songs',
      dateCreated: DateTime.now().millisecondsSinceEpoch,
      systemType: PlaylistEntity.localSongsSystemType,
      songIds: localSongIds,
    );
    await AppDatabase.playlistsStore.add(txn, entity.toMap());
  }

  Future<bool> toggleFavorite(Song song) async {
    final entityId = song.isLocal ? int.tryParse(song.id) : null;

    return _db.transaction((txn) async {
      if (entityId != null) {
        final record = _songsStore.record(entityId);
        final raw = await record.get(txn);
        if (raw == null) return false;

        final entity = SongEntity.fromMap(entityId, raw)
          ..isFavorite = !(raw['isFavorite'] as bool? ?? false);
        await record.put(txn, entity.toMap());
        return entity.isFavorite;
      }

      final youtubeId = song.youtubeId ?? song.id;
      final existing = await _songsStore.findFirst(
        txn,
        finder: Finder(filter: Filter.equals('youtubeId', youtubeId)),
      );

      if (existing != null) {
        final currentlyFavorite =
            existing.value['isFavorite'] as bool? ?? false;
        if (currentlyFavorite) {
          await _songsStore.record(existing.key).delete(txn);
          return false;
        }

        final entity = SongEntity.fromMap(existing.key, existing.value)
          ..isFavorite = true;
        await _songsStore.record(existing.key).put(txn, entity.toMap());
        return true;
      }

      final entity = SongEntity(
        id: 0,
        title: song.title,
        artist: song.artist,
        album: song.album,
        path: '',
        duration: song.duration.inMilliseconds,
        dateAdded: DateTime.now().millisecondsSinceEpoch,
        isFavorite: true,
        youtubeId: youtubeId,
        thumbnailUrl: song.thumbnailUrl,
        cachedAudioPath: song.cachedAudioPath,
        cacheStatus: song.cacheStatus,
        lastVerifiedAt: song.lastVerifiedAt,
      );
      await _songsStore.add(txn, entity.toMap());
      return true;
    });
  }

  Future<SongEntity> ensureSongEntity(Song song) async {
    return _db.transaction((txn) => _findOrCreateEntity(txn, song));
  }

  Future<SongEntity?> findYoutubeById(String youtubeId) async {
    final record = await _songsStore.findFirst(
      _db,
      finder: Finder(filter: Filter.equals('youtubeId', youtubeId)),
    );
    if (record == null) return null;
    return SongEntity.fromMap(record.key, record.value);
  }

  Future<void> updateCacheMetadata(
    Song song, {
    String? cachedAudioPath,
    required SongCacheStatus cacheStatus,
    int? lastVerifiedAt,
  }) async {
    await _db.transaction((txn) async {
      final entity = await _findOrCreateEntity(txn, song);
      entity
        ..cachedAudioPath = cachedAudioPath
        ..cacheStatus = cacheStatus
        ..lastVerifiedAt = lastVerifiedAt;
      await _songsStore.record(entity.id).put(txn, entity.toMap());
    });
  }

  Future<void> incrementPlayCount(Song song) async {
    final id = int.tryParse(song.id);
    if (id == null) return;

    await _db.transaction((txn) async {
      final record = _songsStore.record(id);
      final raw = await record.get(txn);
      if (raw == null) return;

      final entity = SongEntity.fromMap(id, raw)..playCount += 1;
      await record.put(txn, entity.toMap());
    });
  }

  Future<List<Song>> search(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return getAllSongs();

    final records = await _songsStore.find(_db);
    return records
        .map((record) => SongEntity.fromMap(record.key, record.value))
        .where((song) {
          return song.title.toLowerCase().contains(normalized) ||
              song.artist.toLowerCase().contains(normalized) ||
              song.album.toLowerCase().contains(normalized);
        })
        .map(_toSong)
        .toList();
  }

  Song _toSong(SongEntity entity) => entity.toSong();

  Future<SongEntity> _findOrCreateEntity(Transaction txn, Song song) async {
    if (song.isLocal) {
      final id = int.tryParse(song.id);
      if (id != null) {
        final existing = await _songsStore.record(id).get(txn);
        if (existing != null) return SongEntity.fromMap(id, existing);
      }
    }

    final youtubeId = song.youtubeId;
    if (youtubeId != null) {
      final existing = await _songsStore.findFirst(
        txn,
        finder: Finder(filter: Filter.equals('youtubeId', youtubeId)),
      );
      if (existing != null) {
        return SongEntity.fromMap(existing.key, existing.value);
      }
    }

    final id = await _songsStore.add(
      txn,
      SongEntity(
        id: 0,
        title: song.title,
        artist: song.artist,
        album: song.album,
        path: song.localPath ?? '',
        duration: song.duration.inMilliseconds,
        dateAdded: DateTime.now().millisecondsSinceEpoch,
        isFavorite: song.isFavorite,
        youtubeId: song.youtubeId,
        thumbnailUrl: song.thumbnailUrl,
        artworkPath: song.artworkPath,
        cachedAudioPath: song.cachedAudioPath,
        cacheStatus: song.cacheStatus,
        lastVerifiedAt: song.lastVerifiedAt,
      ).toMap(),
    );
    final raw = await _songsStore.record(id).get(txn);
    return SongEntity.fromMap(id, raw!);
  }

  SongEntity _fromSongModel(int id, SongModel song) {
    return SongEntity(
      id: id,
      title: song.title,
      artist: song.artist ?? 'Unknown Artist',
      album: song.album ?? 'Unknown Album',
      path: song.data,
      duration: song.duration ?? 0,
      dateAdded: song.dateAdded ?? DateTime.now().millisecondsSinceEpoch,
    );
  }
}

@riverpod
Future<SongRepository> songRepository(Ref ref) async {
  final db = await AppDatabase.getInstance();
  final mediaStore = ref.read(mediaStoreRepoProvider);
  return SongRepository(db, mediaStore);
}
