import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sembast/sembast.dart';

import '../local/database/app_database.dart';
import '../models/lyrics.dart';
import '../youtube/api_client.dart';

part 'lyrics_repository.g.dart';

const lyricsFoundTtl = Duration(days: 30);
const lyricsMissTtl = Duration(days: 7);

class LyricsCacheStats {
  const LyricsCacheStats({required this.count, required this.bytes});

  final int count;
  final int bytes;
}

class LyricsRepository {
  LyricsRepository(this._db, this._apiClient);

  final Database _db;
  final ApiClient _apiClient;
  final _store = AppDatabase.lyricsStore;

  Future<LyricsEntry> getLyrics(
    LyricsRequest request, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = await getCached(request);
      if (cached != null && !cached.isStale) return cached;
    }

    final response = await _apiClient.fetchLyrics(
      id: request.songId,
      title: request.title,
      artist: request.artist,
      album: request.album,
      durationSeconds: request.durationSeconds,
    );
    final entry = _entryFromResponse(request, response);
    await _store.record(request.cacheKey).put(_db, entry.toMap());
    return entry;
  }

  Future<LyricsEntry?> getCached(LyricsRequest request) async {
    final raw = await _store.record(request.cacheKey).get(_db);
    return raw == null ? null : LyricsEntry.fromMap(raw);
  }

  Future<void> clearCache() async {
    await _store.delete(_db);
  }

  Future<LyricsCacheStats> stats() async {
    final records = await _store.find(_db);
    var bytes = 0;
    for (final record in records) {
      bytes += record.value.toString().length * 2;
    }
    return LyricsCacheStats(count: records.length, bytes: bytes);
  }

  LyricsEntry _entryFromResponse(
    LyricsRequest request,
    Map<String, dynamic> response,
  ) {
    final status = switch (response['status'] as String?) {
      'synced' => LyricsStatus.synced,
      'plain' => LyricsStatus.plain,
      _ => LyricsStatus.notFound,
    };
    final now = DateTime.now();
    final ttl =
        status == LyricsStatus.notFound ? lyricsMissTtl : lyricsFoundTtl;
    final rawLines = response['synced_lines'];
    final lines =
        rawLines is List
            ? rawLines
                .whereType<Map>()
                .map(
                  (line) =>
                      SyncedLyricLine.fromMap(line.cast<String, Object?>()),
                )
                .where((line) => line.text.trim().isNotEmpty)
                .toList()
            : const <SyncedLyricLine>[];

    return LyricsEntry(
      songId: request.songId,
      source: request.source,
      status: lines.isNotEmpty ? LyricsStatus.synced : status,
      lyricsText: response['plain_text'] as String?,
      syncedLines: lines,
      provider: response['provider'] as String?,
      language: response['language'] as String?,
      fetchedAt: now.millisecondsSinceEpoch,
      expiresAt: now.add(ttl).millisecondsSinceEpoch,
      hash: response['etag'] as String? ?? response['hash'] as String?,
    );
  }
}

@riverpod
Future<LyricsRepository> lyricsRepository(Ref ref) async {
  final db = await AppDatabase.getInstance();
  final apiClient = ref.watch(apiClientProvider);
  return LyricsRepository(db, apiClient);
}

@riverpod
Future<LyricsCacheStats> lyricsCacheStats(Ref ref) async {
  final repository = await ref.watch(lyricsRepositoryProvider.future);
  return repository.stats();
}
