import 'package:sembast/sembast.dart';

import '../local/database/app_database.dart';
import '../local/database/mixtape_feedback_entity.dart';
import '../models/song.dart';

class MixtapeFeedbackRepository {
  const MixtapeFeedbackRepository(this._database);

  final Database _database;

  Stream<List<MixtapeFeedbackEntity>> watchAll() async* {
    yield* AppDatabase.mixtapeFeedbackStore
        .query(finder: Finder(sortOrders: [SortOrder('updatedAt', false)]))
        .onSnapshots(_database)
        .map(
          (records) =>
              records
                  .map(
                    (record) =>
                        MixtapeFeedbackEntity.fromMap(record.key, record.value),
                  )
                  .toList(),
        );
  }

  Future<List<MixtapeFeedbackEntity>> getAll() async {
    final records = await AppDatabase.mixtapeFeedbackStore.find(_database);
    return records
        .map(
          (record) => MixtapeFeedbackEntity.fromMap(record.key, record.value),
        )
        .toList();
  }

  Future<void> toggleLike(Song song) async {
    final youtubeId = song.youtubeId ?? song.id;
    final record = AppDatabase.mixtapeFeedbackStore.record(youtubeId);
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await record.get(_database);
    final entity =
        existing == null
              ? _fresh(song, now)
              : MixtapeFeedbackEntity.fromMap(youtubeId, existing)
          ..title = song.title
          ..artist = song.artist
          ..album = song.album
          ..liked = !(existing?['liked'] as bool? ?? false)
          ..lastLikedAt = now
          ..updatedAt = now;
    await record.put(_database, entity.toMap());
  }

  Future<void> markLiked(Song song) async {
    final youtubeId = song.youtubeId ?? song.id;
    final record = AppDatabase.mixtapeFeedbackStore.record(youtubeId);
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await record.get(_database);
    final entity =
        existing == null
              ? _fresh(song, now)
              : MixtapeFeedbackEntity.fromMap(youtubeId, existing)
          ..title = song.title
          ..artist = song.artist
          ..album = song.album
          ..liked = true
          ..lastLikedAt = now
          ..updatedAt = now;
    await record.put(_database, entity.toMap());
  }

  Future<void> recordSkip(Song song) async {
    final youtubeId = song.youtubeId ?? song.id;
    final record = AppDatabase.mixtapeFeedbackStore.record(youtubeId);
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await record.get(_database);
    final entity =
        existing == null
              ? _fresh(song, now)
              : MixtapeFeedbackEntity.fromMap(youtubeId, existing)
          ..title = song.title
          ..artist = song.artist
          ..album = song.album
          ..skippedCount = (existing?['skippedCount'] as int? ?? 0) + 1
          ..lastSkippedAt = now
          ..updatedAt = now;
    await record.put(_database, entity.toMap());
  }

  Future<void> markNotInterested(Song song) async {
    final youtubeId = song.youtubeId ?? song.id;
    final record = AppDatabase.mixtapeFeedbackStore.record(youtubeId);
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await record.get(_database);
    final entity =
        existing == null
              ? _fresh(song, now)
              : MixtapeFeedbackEntity.fromMap(youtubeId, existing)
          ..title = song.title
          ..artist = song.artist
          ..album = song.album
          ..liked = false
          ..skippedCount = (existing?['skippedCount'] as int? ?? 0) + 3
          ..lastSkippedAt = now
          ..updatedAt = now;
    await record.put(_database, entity.toMap());
  }

  MixtapeFeedbackEntity _fresh(Song song, int now) {
    return MixtapeFeedbackEntity(
      youtubeId: song.youtubeId ?? song.id,
      title: song.title,
      artist: song.artist,
      album: song.album,
      updatedAt: now,
    );
  }
}
