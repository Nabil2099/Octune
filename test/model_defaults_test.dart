import 'package:flutter_test/flutter_test.dart';
import 'package:octune/data/local/database/history_entity.dart';
import 'package:octune/data/local/database/song_entity.dart';
import 'package:octune/data/models/song.dart';
import 'package:octune/providers/search_provider.dart';

void main() {
  test('SongEntity defaults uncached YouTube metadata safely', () {
    final entity = SongEntity.fromMap(1, {
      'title': 'Song',
      'artist': 'Artist',
      'album': 'Album',
      'path': '',
      'duration': 123,
      'dateAdded': 456,
      'youtubeId': 'abc',
    });

    expect(entity.cacheStatus, SongCacheStatus.none);
    expect(entity.cachedAudioPath, isNull);
    expect(entity.lastVerifiedAt, isNull);
    expect(entity.toSong().cacheStatus, SongCacheStatus.none);
  });

  test('HistoryEntity progress fields default to no resume progress', () {
    final entity = HistoryEntity.fromMap(1, {'playedAt': 10});

    expect(entity.lastPositionMs, isNull);
    expect(entity.lastPlayedAt, isNull);
  });

  test('Search scopes are distinct provider keys', () {
    expect(SearchScope.main, isNot(SearchScope.playlistAdd));
    expect(
      searchProvider(SearchScope.main),
      isNot(searchProvider(SearchScope.playlistAdd)),
    );
  });
}
