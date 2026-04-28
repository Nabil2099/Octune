import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sembast/sembast.dart';

import '../local/database/app_database.dart';
import '../local/database/history_entity.dart';
import '../local/database/song_entity.dart';
import '../models/song.dart';

part 'history_repository.g.dart';

class HistoryRepository {
  const HistoryRepository();

  Stream<List<Song>> watchRecentlyPlayed({int limit = 20}) async* {
    final db = await AppDatabase.getInstance();
    yield* AppDatabase.historyStore
        .query(finder: Finder(sortOrders: [SortOrder('playedAt', false)]))
        .onSnapshots(db)
        .asyncMap((records) async {
          final results = <Song>[];
          final seenIds = <String>{};

          for (final record in records) {
            if (results.length >= limit) break;
            final entry = HistoryEntity.fromMap(record.key, record.value);

            if (entry.youtubeId != null) {
              if (seenIds.contains(entry.youtubeId!)) continue;
              seenIds.add(entry.youtubeId!);
              results.add(
                Song(
                  id: entry.youtubeId!,
                  title: entry.title ?? 'Unknown title',
                  artist: entry.artist ?? 'Unknown artist',
                  album: 'YouTube Music',
                  duration: Duration(milliseconds: entry.duration ?? 0),
                  source: SongSource.youtube,
                  youtubeId: entry.youtubeId,
                  thumbnailUrl: entry.thumbnailUrl,
                ),
              );
              continue;
            }

            final localSongId = entry.localSongId;
            if (localSongId == null) continue;

            final songId = localSongId.toString();
            if (seenIds.contains(songId)) continue;

            final rawSong = await AppDatabase.songsStore
                .record(localSongId)
                .get(db);
            if (rawSong == null) continue;

            seenIds.add(songId);
            results.add(SongEntity.fromMap(localSongId, rawSong).toSong());
          }

          return results;
        });
  }

  Future<void> recordPlay(Song song) async {
    final db = await AppDatabase.getInstance();
    await db.transaction((txn) async {
      final item = HistoryEntity(
        id: 0,
        playedAt: DateTime.now().millisecondsSinceEpoch,
      );

      if (song.isYoutube) {
        item
          ..youtubeId = song.youtubeId
          ..title = song.title
          ..artist = song.artist
          ..thumbnailUrl = song.thumbnailUrl
          ..duration = song.duration.inMilliseconds;
      } else {
        final id = int.tryParse(song.id);
        if (id != null) {
          final record = AppDatabase.songsStore.record(id);
          final raw = await record.get(txn);
          if (raw != null) {
            final entity = SongEntity.fromMap(id, raw)..playCount += 1;
            await record.put(txn, entity.toMap());
            item.localSongId = id;
          }
        }
      }

      await AppDatabase.historyStore.add(txn, item.toMap());
    });
  }
}

@riverpod
HistoryRepository historyRepository(Ref ref) {
  return const HistoryRepository();
}
