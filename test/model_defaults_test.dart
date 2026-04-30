import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:octune/core/utils/youtube_link_parser.dart';
import 'package:octune/data/local/database/history_entity.dart';
import 'package:octune/data/local/database/song_entity.dart';
import 'package:octune/data/models/discovery.dart';
import 'package:octune/data/models/lyrics.dart';
import 'package:octune/data/models/song.dart';
import 'package:octune/presentation/player/lyrics_view.dart';
import 'package:octune/providers/search_provider.dart';
import 'package:octune/providers/settings_provider.dart';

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

  test('YouTube link parser extracts supported video URLs', () {
    const id = 'dQw4w9WgXcQ';

    expect(extractYoutubeVideoId('https://www.youtube.com/watch?v=$id'), id);
    expect(extractYoutubeVideoId('https://music.youtube.com/watch?v=$id'), id);
    expect(extractYoutubeVideoId('https://youtu.be/$id'), id);
    expect(extractYoutubeVideoId('https://youtube.com/shorts/$id'), id);
    expect(extractYoutubeVideoId('https://www.youtube.com/embed/$id'), id);
  });

  test('YouTube link parser handles URL variants and rejects non-videos', () {
    const id = 'dQw4w9WgXcQ';

    expect(
      extractYoutubeVideoId('www.youtube.com/watch?v=$id&list=PL123&t=42s'),
      id,
    );
    expect(
      parseYoutubeVideoLink(
        'https://www.youtube.com/playlist?list=PL123',
      ).isYoutubeUrl,
      isTrue,
    );
    expect(
      parseYoutubeVideoLink(
        'https://www.youtube.com/playlist?list=PL123',
      ).videoId,
      isNull,
    );
    expect(parseYoutubeVideoLink('jazz for focus').isYoutubeUrl, isFalse);
    expect(extractYoutubeVideoId('https://example.com/watch?v=$id'), isNull);
  });

  test('Synced lyric line index follows playback position', () {
    const lines = [
      SyncedLyricLine(startMs: 1000, endMs: 2500, text: 'First'),
      SyncedLyricLine(startMs: 2500, endMs: 5000, text: 'Second'),
      SyncedLyricLine(startMs: 5000, text: 'Third'),
    ];

    expect(lyricLineIndexForPosition(lines, Duration.zero), -1);
    expect(
      lyricLineIndexForPosition(lines, const Duration(milliseconds: 1000)),
      0,
    );
    expect(
      lyricLineIndexForPosition(lines, const Duration(milliseconds: 3000)),
      1,
    );
    expect(
      lyricLineIndexForPosition(lines, const Duration(milliseconds: 9000)),
      2,
    );
  });

  test('LyricsEntry stale cache logic respects expiry', () {
    final now = DateTime.now().millisecondsSinceEpoch;
    final fresh = LyricsEntry(
      songId: 'song',
      source: LyricsSource.youtube,
      status: LyricsStatus.plain,
      lyricsText: 'words',
      fetchedAt: now,
      expiresAt: now + 10000,
    );
    final stale = LyricsEntry(
      songId: 'song',
      source: LyricsSource.youtube,
      status: LyricsStatus.notFound,
      fetchedAt: now - 20000,
      expiresAt: now - 10000,
    );

    expect(fresh.isStale, isFalse);
    expect(stale.isStale, isTrue);
    expect(fresh.hasLyrics, isTrue);
    expect(stale.hasLyrics, isFalse);
  });

  test('Discovery modes round-trip backend values', () {
    expect(DiscoveryMode.freshFinds.apiValue, 'fresh_finds');
    expect(DiscoveryMode.deepCuts.label, 'Deep Cuts');
    expect(DiscoveryMode.fromApi('same_vibe'), DiscoveryMode.sameVibe);
    expect(DiscoveryMode.fromApi('unknown'), DiscoveryMode.mixtape);
  });

  test('Discovery response flattens section songs', () {
    const song = Song(
      id: 'yt',
      title: 'Song',
      artist: 'Artist',
      album: 'YouTube',
      duration: Duration.zero,
      source: SongSource.youtube,
      youtubeId: 'yt',
    );
    const response = DiscoveryResponse(
      model: 'test',
      mode: DiscoveryMode.mixtape,
      sections: [
        DiscoverySection(
          id: 'same_vibe',
          title: 'Same Vibe',
          items: [DiscoveryItem(song: song, score: 0.9, reason: 'match')],
        ),
      ],
    );

    expect(response.allSongs, [song]);
  });

  testWidgets('LyricsView shows disabled state without fetching lyrics', (
    tester,
  ) async {
    const song = Song(
      id: 'yt',
      title: 'Song',
      artist: 'Artist',
      album: 'Album',
      duration: Duration(minutes: 3),
      source: SongSource.youtube,
      youtubeId: 'yt',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsProvider.overrideWithValue(
            const AppSettingsState(lyricsEnabled: false),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: LyricsView(song: song))),
      ),
    );

    expect(find.text('Lyrics Layer is off'), findsOneWidget);
    expect(find.text('Enable Lyrics'), findsOneWidget);
  });
}
