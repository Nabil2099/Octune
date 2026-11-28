import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:octune/app_dependencies.dart';
import 'package:octune/core/diagnostics/crash_reporter.dart';
import 'package:octune/core/state/load_state.dart';
import 'package:octune/core/utils/youtube_link_parser.dart';
import 'package:octune/data/local/database/history_entity.dart';
import 'package:octune/data/local/database/song_entity.dart';
import 'package:octune/data/models/discovery.dart';
import 'package:octune/data/models/discovery_context.dart';
import 'package:octune/data/models/lyrics.dart';
import 'package:octune/data/models/smart_playlist.dart';
import 'package:octune/data/models/song.dart';
import 'package:octune/data/repositories/lyrics_repository.dart';
import 'package:octune/data/repositories/playlist_repository.dart';
import 'package:octune/features/audio/application/player_bloc.dart';
import 'package:octune/features/audio/application/player_state.dart';
import 'package:octune/features/lyrics/application/lyrics_bloc.dart';
import 'package:octune/features/playlists/application/playlists_bloc.dart';
import 'package:octune/features/search/application/search_bloc.dart';
import 'package:octune/features/search/application/search_state.dart';
import 'package:octune/features/settings/application/settings_bloc.dart';
import 'package:octune/features/settings/application/settings_event.dart';
import 'package:octune/features/settings/application/settings_state.dart';
import 'package:octune/presentation/pages/search/search_page.dart';
import 'package:octune/presentation/player/lyrics_view.dart';
import 'package:octune/presentation/player/mini_player.dart';
import 'package:octune/services/audio/audio_queue_manager.dart';
import 'package:sembast/sembast_memory.dart';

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

  test('Tidal Shift settings only allow supported transition lengths', () {
    expect(sanitizeTidalShiftSeconds(0), 0);
    expect(sanitizeTidalShiftSeconds(2), 2);
    expect(sanitizeTidalShiftSeconds(5), 5);
    expect(sanitizeTidalShiftSeconds(null), defaultTidalShiftSeconds);
    expect(sanitizeTidalShiftSeconds(99), defaultTidalShiftSeconds);
  });

  test('Search scopes keep independent results', () {
    const original = SearchState();
    const loading = Loading<SearchResults>();
    final changed = original.update(SearchScope.main, loading);
    expect(changed.forScope(SearchScope.main), loading);
    expect(changed.forScope(SearchScope.playlistAdd), original.playlistAdd);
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

  test('Lyrics auto-scroll target centers and clamps active line', () {
    expect(
      lyricsAutoScrollTarget(
        currentOffset: 100,
        itemTop: 220,
        itemHeight: 40,
        viewportHeight: 400,
        minScrollExtent: 0,
        maxScrollExtent: 1000,
      ),
      160,
    );

    expect(
      lyricsAutoScrollTarget(
        currentOffset: 0,
        itemTop: 20,
        itemHeight: 20,
        viewportHeight: 400,
        minScrollExtent: 0,
        maxScrollExtent: 1000,
      ),
      0,
    );

    expect(
      lyricsAutoScrollTarget(
        currentOffset: 960,
        itemTop: 380,
        itemHeight: 80,
        viewportHeight: 400,
        minScrollExtent: 0,
        maxScrollExtent: 1000,
      ),
      1000,
    );
  });

  test('Mini player swipe action maps direction and threshold', () {
    expect(
      miniPlayerSwipeAction(delta: -80, controlsBlocked: false),
      MiniPlayerSwipeAction.next,
    );
    expect(
      miniPlayerSwipeAction(delta: 80, controlsBlocked: false),
      MiniPlayerSwipeAction.previous,
    );
    expect(
      miniPlayerSwipeAction(delta: 20, controlsBlocked: false),
      MiniPlayerSwipeAction.none,
    );
    expect(
      miniPlayerSwipeAction(delta: -80, controlsBlocked: true),
      MiniPlayerSwipeAction.none,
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

  test('Discovery item keeps optional score explanation', () {
    const song = Song(
      id: 'yt',
      title: 'Song',
      artist: 'Artist',
      album: 'YouTube',
      duration: Duration.zero,
      source: SongSource.youtube,
      youtubeId: 'yt',
    );
    const item = DiscoveryItem(
      song: song,
      score: 0.9,
      reason: 'match',
      explanation: {'semantic': 0.7, 'note': 'fresh'},
    );

    expect(item.explanation['semantic'], 0.7);
    expect(item.explanation['note'], 'fresh');
  });

  test(
    'Smart playlist sorting supports title, play count, and cache status',
    () {
      const alpha = Song(
        id: '1',
        title: 'Alpha',
        artist: 'Zed',
        album: 'Album B',
        duration: Duration.zero,
        source: SongSource.youtube,
        youtubeId: 'a',
        playCount: 2,
        cacheStatus: SongCacheStatus.none,
      );
      const beta = Song(
        id: '2',
        title: 'Beta',
        artist: 'Ann',
        album: 'Album A',
        duration: Duration.zero,
        source: SongSource.youtube,
        youtubeId: 'b',
        playCount: 9,
        cacheStatus: SongCacheStatus.cached,
      );

      expect(sortSongs([beta, alpha], SongSortMode.title), [alpha, beta]);
      expect(sortSongs([alpha, beta], SongSortMode.mostPlayed), [beta, alpha]);
      expect(sortSongs([alpha, beta], SongSortMode.downloadStatus), [
        beta,
        alpha,
      ]);
    },
  );

  test(
    'Discovery context serializes favorites, playlists, queue, and recents',
    () {
      const song = Song(
        id: 'yt',
        title: 'Song',
        artist: 'Artist',
        album: 'YouTube',
        duration: Duration(seconds: 3),
        source: SongSource.youtube,
        youtubeId: 'yt',
        thumbnailUrl: 'https://img.example/yt.jpg',
      );
      const context = DiscoveryContext(
        favorites: [song],
        playlists: [
          DiscoveryPlaylistContext(name: 'Drive', songs: [song]),
        ],
        currentQueue: [song],
        recentlyPlayed: [song],
      );

      final json = context.toJson();

      expect(json['favorites'], isA<List<Object?>>());
      expect(json['playlists'], isA<List<Object?>>());
      expect(json['current_queue'], isA<List<Object?>>());
      expect(json['recently_played'], isA<List<Object?>>());
      expect(context.cacheKey, contains('yt'));
    },
  );

  test('Queue identity dedupes YouTube songs by video id', () {
    const first = Song(
      id: 'local-id',
      title: 'Song',
      artist: 'Artist',
      album: 'YouTube',
      duration: Duration.zero,
      source: SongSource.youtube,
      youtubeId: 'video-id',
    );
    const second = Song(
      id: 'video-id',
      title: 'Song alt',
      artist: 'Artist',
      album: 'YouTube',
      duration: Duration.zero,
      source: SongSource.youtube,
    );

    expect(queueIdentityForSong(first), queueIdentityForSong(second));
  });

  test('Search playback window uses stable song identity', () {
    const first = Song(
      id: 'video-a',
      title: 'Song A',
      artist: 'Artist',
      album: 'YouTube',
      duration: Duration.zero,
      source: SongSource.youtube,
      youtubeId: 'video-a',
    );
    const second = Song(
      id: 'video-b',
      title: 'Song B',
      artist: 'Artist',
      album: 'YouTube',
      duration: Duration.zero,
      source: SongSource.youtube,
      youtubeId: 'video-b',
    );
    const selected = Song(
      id: 'search-result-b',
      title: 'Song B',
      artist: 'Artist',
      album: 'YouTube',
      duration: Duration.zero,
      source: SongSource.youtube,
      youtubeId: 'video-b',
    );

    final window = buildPlaybackWindow([first, second], selected);

    expect(window, hasLength(2));
    expect(window[1].youtubeId, 'video-b');
  });

  testWidgets(
    'app injects one database into its playlist BLoC and repository',
    (tester) async {
      final database =
          (await tester.runAsync(() async {
            final database = await databaseFactoryMemory.openDatabase(
              'octune-di-test',
            );
            await PlaylistRepository(database).create('Road trip');
            return database;
          }))!;
      addTearDown(database.close);
      late PlaylistsBloc playlists;
      late PlaylistRepository repository;

      await tester.pumpWidget(
        AppDependencies(
          database: database,
          crashReporter: const CrashReporter(dsn: ''),
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                expect(context.read<Database>(), same(database));
                expect(context.read<SearchBloc>().state, const SearchState());
                playlists = context.read<PlaylistsBloc>();
                repository = context.read<PlaylistRepository>();
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      final saved = await tester.runAsync(repository.getAll);
      expect(saved?.last.name, 'Road trip');
      expect(playlists.isClosed, isFalse);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
  );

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

    final settings = SettingsBloc(_UnusedDatabase());
    addTearDown(settings.close);
    settings.add(const LyricsEnabledChanged(false));
    await settings.stream.firstWhere((state) => !state.lyricsEnabled);

    await tester.pumpWidget(
      BlocProvider.value(
        value: settings,
        child: const MaterialApp(home: Scaffold(body: LyricsView(song: song))),
      ),
    );

    expect(find.text('Lyrics Layer is off'), findsOneWidget);
    expect(find.text('Enable Lyrics'), findsOneWidget);
  });

  testWidgets('LyricsView taps synced line at its timestamp', (tester) async {
    const song = Song(
      id: 'yt',
      title: 'Song',
      artist: 'Artist',
      album: 'Album',
      duration: Duration(minutes: 3),
      source: SongSource.youtube,
      youtubeId: 'yt',
    );
    const entry = LyricsEntry(
      songId: 'yt',
      source: LyricsSource.youtube,
      status: LyricsStatus.synced,
      fetchedAt: 1,
      expiresAt: 9999999999999,
      syncedLines: [
        SyncedLyricLine(startMs: 1000, endMs: 2500, text: 'First'),
        SyncedLyricLine(startMs: 2500, endMs: 5000, text: 'Second'),
      ],
    );
    Duration? tappedPosition;

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(
            create:
                (_) =>
                    SettingsBloc(_UnusedDatabase())
                      ..add(const LyricsAutoScrollChanged(false)),
          ),
          BlocProvider<PlayerBloc>(
            create:
                (_) => _PlayerSnapshot(
                  const PlayerState(
                    song: song,
                    position: Duration(milliseconds: 1200),
                    total: Duration(minutes: 3),
                  ),
                ),
          ),
          BlocProvider(create: (_) => LyricsBloc(_LyricsStub(entry))),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: LyricsView(
              song: song,
              onSyncedLyricTap: (position) => tappedPosition = position,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Second'));

    expect(tappedPosition, const Duration(milliseconds: 2500));
  });
}

class _UnusedDatabase extends Fake implements Database {}

class _PlayerSnapshot extends Fake implements PlayerBloc {
  _PlayerSnapshot(this.state);

  @override
  final PlayerState state;

  @override
  Stream<PlayerState> get stream => const Stream.empty();

  @override
  Future<void> close() async {}
}

class _LyricsStub extends Fake implements LyricsRepository {
  _LyricsStub(this.entry);

  final LyricsEntry entry;

  @override
  Future<LyricsEntry> getLyrics(
    LyricsRequest request, {
    bool forceRefresh = false,
  }) async => entry;
}
