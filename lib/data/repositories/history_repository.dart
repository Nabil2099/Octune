import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sembast/sembast.dart';

import '../local/database/app_database.dart';
import '../local/database/history_entity.dart';
import '../local/database/song_entity.dart';
import '../models/song.dart';

part 'history_repository.g.dart';

class ContinueListeningItem {
  const ContinueListeningItem({
    required this.song,
    required this.position,
    required this.total,
    required this.lastPlayedAt,
  });

  final Song song;
  final Duration position;
  final Duration total;
  final DateTime lastPlayedAt;

  double get progress {
    if (total.inMilliseconds <= 0) return 0;
    return (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
  }
}

class SongStat {
  const SongStat({
    required this.song,
    required this.plays,
    required this.listened,
  });

  final Song song;
  final int plays;
  final Duration listened;
}

class ArtistStat {
  const ArtistStat({
    required this.name,
    required this.plays,
    required this.listened,
  });

  final String name;
  final int plays;
  final Duration listened;
}

class SourceSplit {
  const SourceSplit({
    required this.localPlays,
    required this.youtubePlays,
    required this.localListened,
    required this.youtubeListened,
  });

  final int localPlays;
  final int youtubePlays;
  final Duration localListened;
  final Duration youtubeListened;

  int get totalPlays => localPlays + youtubePlays;
  Duration get totalListened => localListened + youtubeListened;
}

class ListeningStats {
  const ListeningStats({
    required this.totalPlays,
    required this.totalListened,
    required this.sourceSplit,
    required this.topSongs,
    required this.topArtists,
  });

  final int totalPlays;
  final Duration totalListened;
  final SourceSplit sourceSplit;
  final List<SongStat> topSongs;
  final List<ArtistStat> topArtists;

  bool get isEmpty => totalPlays == 0;
}

class _SongAccumulator {
  _SongAccumulator({required this.song});

  final Song song;
  int plays = 0;
  Duration listened = Duration.zero;
}

class _ArtistAccumulator {
  int plays = 0;
  Duration listened = Duration.zero;
}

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

  Stream<List<ContinueListeningItem>> watchContinueListening({
    int limit = 10,
  }) async* {
    final db = await AppDatabase.getInstance();
    yield* AppDatabase.historyStore
        .query(finder: Finder(sortOrders: [SortOrder('lastPlayedAt', false)]))
        .onSnapshots(db)
        .asyncMap((records) async {
          final results = <ContinueListeningItem>[];
          final seenIds = <String>{};

          for (final record in records) {
            if (results.length >= limit) break;
            final entry = HistoryEntity.fromMap(record.key, record.value);
            final positionMs = entry.lastPositionMs ?? 0;
            final durationMs = entry.duration ?? 0;
            if (positionMs < 30000 || durationMs <= 0) continue;
            if (positionMs / durationMs >= 0.9) continue;

            final song = await _songFromHistory(db, entry);
            if (song == null) continue;
            final key = song.youtubeId ?? song.id;
            if (seenIds.contains(key)) continue;
            seenIds.add(key);

            results.add(
              ContinueListeningItem(
                song: song,
                position: Duration(milliseconds: positionMs),
                total: Duration(milliseconds: durationMs),
                lastPlayedAt: DateTime.fromMillisecondsSinceEpoch(
                  entry.lastPlayedAt ?? entry.playedAt,
                ),
              ),
            );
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
          ..youtubeId = song.youtubeId ?? song.id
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

  Future<void> savePosition(
    Song song,
    Duration position,
    Duration total,
  ) async {
    if (position <= Duration.zero) return;

    final db = await AppDatabase.getInstance();
    await db.transaction((txn) async {
      final record = await _latestRecordForSong(txn, song);
      final now = DateTime.now().millisecondsSinceEpoch;
      if (record == null) {
        final item = HistoryEntity(id: 0, playedAt: now);
        _populateSongFields(item, song);
        item
          ..duration =
              total.inMilliseconds > 0
                  ? total.inMilliseconds
                  : song.duration.inMilliseconds
          ..lastPositionMs = position.inMilliseconds
          ..lastPlayedAt = now;
        await AppDatabase.historyStore.add(txn, item.toMap());
        return;
      }

      final item =
          HistoryEntity.fromMap(record.key, record.value)
            ..duration =
                total.inMilliseconds > 0
                    ? total.inMilliseconds
                    : song.duration.inMilliseconds
            ..lastPositionMs = position.inMilliseconds
            ..lastPlayedAt = now;
      await AppDatabase.historyStore.record(record.key).put(txn, item.toMap());
    });
  }

  Future<ListeningStats> allTimeStats({
    int topSongLimit = 8,
    int topArtistLimit = 8,
  }) async {
    final db = await AppDatabase.getInstance();
    final records = await AppDatabase.historyStore.find(db);
    final songsByKey = <String, _SongAccumulator>{};
    final artistsByName = <String, _ArtistAccumulator>{};
    var localPlays = 0;
    var youtubePlays = 0;
    var localListened = Duration.zero;
    var youtubeListened = Duration.zero;

    for (final record in records) {
      final entry = HistoryEntity.fromMap(record.key, record.value);
      final song = await _songFromHistory(db, entry);
      if (song == null) continue;

      final listened = _listenedDuration(entry, song);
      if (song.isYoutube) {
        youtubePlays += 1;
        youtubeListened += listened;
      } else {
        localPlays += 1;
        localListened += listened;
      }

      final songKey = song.youtubeId ?? song.id;
      final songStat = songsByKey.putIfAbsent(
        songKey,
        () => _SongAccumulator(song: song),
      );
      songStat
        ..plays += 1
        ..listened += listened;

      final artistName = song.artist.trim().isEmpty ? 'Unknown' : song.artist;
      final artistStat = artistsByName.putIfAbsent(
        artistName,
        _ArtistAccumulator.new,
      );
      artistStat
        ..plays += 1
        ..listened += listened;
    }

    final topSongs =
        songsByKey.values
            .map(
              (stat) => SongStat(
                song: stat.song,
                plays: stat.plays,
                listened: stat.listened,
              ),
            )
            .toList()
          ..sort(_compareSongStats);
    final topArtists =
        artistsByName.entries
            .map(
              (entry) => ArtistStat(
                name: entry.key,
                plays: entry.value.plays,
                listened: entry.value.listened,
              ),
            )
            .toList()
          ..sort(_compareArtistStats);

    final sourceSplit = SourceSplit(
      localPlays: localPlays,
      youtubePlays: youtubePlays,
      localListened: localListened,
      youtubeListened: youtubeListened,
    );

    return ListeningStats(
      totalPlays: sourceSplit.totalPlays,
      totalListened: sourceSplit.totalListened,
      sourceSplit: sourceSplit,
      topSongs: topSongs.take(topSongLimit).toList(),
      topArtists: topArtists.take(topArtistLimit).toList(),
    );
  }

  Future<List<Song>> recentYoutubeSongs({int limit = 20}) async {
    final db = await AppDatabase.getInstance();
    final records = await AppDatabase.historyStore.find(
      db,
      finder: Finder(sortOrders: [SortOrder('playedAt', false)]),
    );
    final results = <Song>[];
    final seenIds = <String>{};

    for (final record in records) {
      if (results.length >= limit) break;
      final entry = HistoryEntity.fromMap(record.key, record.value);
      final youtubeId = entry.youtubeId;
      if (youtubeId == null || seenIds.contains(youtubeId)) continue;
      seenIds.add(youtubeId);
      results.add(
        Song(
          id: youtubeId,
          title: entry.title ?? 'Unknown title',
          artist: entry.artist ?? 'Unknown artist',
          album: 'YouTube Music',
          duration: Duration(milliseconds: entry.duration ?? 0),
          source: SongSource.youtube,
          youtubeId: youtubeId,
          thumbnailUrl: entry.thumbnailUrl,
        ),
      );
    }

    return results;
  }

  Future<RecordSnapshot<int, Map<String, Object?>>?> _latestRecordForSong(
    Transaction txn,
    Song song,
  ) {
    final youtubeId = song.youtubeId ?? (song.isYoutube ? song.id : null);
    if (youtubeId != null) {
      return AppDatabase.historyStore.findFirst(
        txn,
        finder: Finder(
          filter: Filter.equals('youtubeId', youtubeId),
          sortOrders: [SortOrder('playedAt', false)],
        ),
      );
    }

    final localId = int.tryParse(song.id);
    if (localId == null) return Future.value(null);
    return AppDatabase.historyStore.findFirst(
      txn,
      finder: Finder(
        filter: Filter.equals('localSongId', localId),
        sortOrders: [SortOrder('playedAt', false)],
      ),
    );
  }

  Future<Song?> _songFromHistory(Database db, HistoryEntity entry) async {
    if (entry.youtubeId != null) {
      return Song(
        id: entry.youtubeId!,
        title: entry.title ?? 'Unknown title',
        artist: entry.artist ?? 'Unknown artist',
        album: 'YouTube Music',
        duration: Duration(milliseconds: entry.duration ?? 0),
        source: SongSource.youtube,
        youtubeId: entry.youtubeId,
        thumbnailUrl: entry.thumbnailUrl,
      );
    }

    final localSongId = entry.localSongId;
    if (localSongId == null) return null;
    final rawSong = await AppDatabase.songsStore.record(localSongId).get(db);
    if (rawSong == null) return null;
    return SongEntity.fromMap(localSongId, rawSong).toSong();
  }

  void _populateSongFields(HistoryEntity item, Song song) {
    if (song.isYoutube) {
      item
        ..youtubeId = song.youtubeId ?? song.id
        ..title = song.title
        ..artist = song.artist
        ..thumbnailUrl = song.thumbnailUrl
        ..duration = song.duration.inMilliseconds;
    } else {
      item.localSongId = int.tryParse(song.id);
    }
  }

  Duration _listenedDuration(HistoryEntity entry, Song song) {
    final position = entry.lastPositionMs ?? 0;
    if (position > 0) return Duration(milliseconds: position);

    final duration = entry.duration ?? song.duration.inMilliseconds;
    if (duration <= 0) return Duration.zero;
    return Duration(milliseconds: duration);
  }

  int _compareSongStats(SongStat a, SongStat b) {
    final plays = b.plays.compareTo(a.plays);
    if (plays != 0) return plays;
    return b.listened.compareTo(a.listened);
  }

  int _compareArtistStats(ArtistStat a, ArtistStat b) {
    final plays = b.plays.compareTo(a.plays);
    if (plays != 0) return plays;
    return b.listened.compareTo(a.listened);
  }
}

@riverpod
HistoryRepository historyRepository(Ref ref) {
  return const HistoryRepository();
}

@riverpod
Stream<List<ContinueListeningItem>> continueListening(Ref ref) {
  return ref.watch(historyRepositoryProvider).watchContinueListening();
}
