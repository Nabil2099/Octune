# 🛠 02_DEV_PROMPT.md — Octune Flutter Development Master Prompt

> Feed this to Cursor Agent at the start of every session.
> Start every new Cursor chat with: "Follow 02_DEV_PROMPT.md strictly."
> Logo specs → 00_LOGO_PROMPT.md | UI specs → 01_DESIGN_PROMPT.md

---

## 🔒 HARD RULES — NEVER VIOLATE

These apply to every single file generated in this project, no exceptions:

```
✦ Riverpod 3.x + code-gen ONLY.
  No manual providers, no ChangeNotifier, no Provider package.
  Every provider uses @riverpod annotation.
  Run build_runner after any provider change.

✦ Color opacity:
  ALWAYS  → .withValues(alpha: x)
  NEVER   → .withOpacity(x)   [deprecated in Dart 3.x]

✦ Card theme:
  ALWAYS  → CardThemeData(...)
  NEVER   → CardTheme(...)    [type mismatch in Material 3]

✦ Back navigation:
  ALWAYS  → PopScope(canPop: ..., onPopInvokedWithResult: ...)
  NEVER   → WillPopScope     [removed in Flutter 3.x]

✦ TextTheme names — Material 3 ONLY:
  bodyLarge / bodyMedium / bodySmall
  titleLarge / titleMedium / titleSmall
  displayLarge / displayMedium / displaySmall
  labelLarge / labelMedium / labelSmall
  headlineLarge / headlineMedium / headlineSmall
  NEVER: headline1-6, bodyText1-2, subtitle1-2, button, overline, caption

✦ Buttons — Material 3 ONLY:
  FilledButton / OutlinedButton / TextButton / IconButton.filled
  NEVER: RaisedButton, FlatButton, ElevatedButton (old style)

✦ Theme:   ALWAYS useMaterial3: true
✦ Dart:    ^3.7.0
✦ Flutter: >=3.29.0
✦ Packages: always latest stable from pub.dev at time of generation

✦ No hardcoded Color(0xFF...) in widget files — always use AppColors.*
✦ No business logic in widgets — widgets call providers only
✦ No setState for shared state
✦ No BuildContext passed into providers
- use design screens in @Design folder only as source of design to create
```

---

## 📦 Project Identity

```
App name:     Octune
Package:      com.octune.app
Description:  Deep-water themed music player — local files + YouTube Music streaming
Flutter:      >=3.29.0
Dart:         ^3.7.0
```

---

## 🎨 AppColors (Reference These Everywhere)

```dart
// lib/core/theme/app_colors.dart
class AppColors {
  AppColors._();

  static const deepWater   = Color(0xFF1A4057);
  static const midWater    = Color(0xFF4B7D98);
  static const raspberry   = Color(0xFFD16A82);
  static const brightLight = Color(0xFFE2F1F8);
  static const shadowGrey  = Color(0xFF86707C);

  // Derived surfaces
  static const surface          = Color(0xFF122D3E);
  static const surfaceContainer = Color(0xFF1E4D69);
  static const surfaceHigh      = Color(0xFF264F6A);
}
```

---

## 🗂 Folder Structure

```
lib/
├── main.dart
├── app.dart
├── core/
│   ├── theme/
│   │   ├── app_colors.dart
│   │   ├── app_theme.dart
│   │   └── app_text_styles.dart
│   ├── router/
│   │   └── app_router.dart
│   └── utils/
│       ├── duration_formatter.dart
│       └── artwork_helper.dart
│
├── data/
│   ├── local/
│   │   ├── database/
│   │   │   ├── app_database.dart
│   │   │   ├── song_entity.dart          ← Isar collection
│   │   │   ├── playlist_entity.dart
│   │   │   └── history_entity.dart
│   │   └── media_store/
│   │       └── media_store_repo.dart     ← on_audio_query scan
│   ├── youtube/
│   │   ├── yt_music_client.dart          ← youtube_explode_dart wrapper
│   │   ├── yt_search_repo.dart
│   │   ├── yt_stream_repo.dart           ← resolves stream URL
│   │   └── yt_models.dart                ← YtSong, YtAlbum, YtArtist
│   ├── models/
│   │   ├── song.dart                     ← unified model (local + YT)
│   │   ├── playlist.dart
│   │   ├── album.dart
│   │   └── artist.dart
│   └── repositories/
│       ├── song_repository.dart          ← merges local + YT results
│       ├── playlist_repository.dart
│       └── history_repository.dart
│
├── services/
│   ├── audio/
│   │   ├── audio_service_handler.dart
│   │   ├── audio_queue_manager.dart
│   │   └── audio_effects.dart
│   └── lyrics/
│       ├── lrc_parser.dart
│       └── lyrics_sync_service.dart
│
├── providers/
│   ├── audio_provider.dart
│   ├── song_provider.dart
│   ├── playlist_provider.dart
│   ├── queue_provider.dart
│   ├── now_playing_provider.dart
│   ├── search_provider.dart             ← searches both local + YT
│   └── youtube_provider.dart
│
└── presentation/
    ├── pages/
    │   ├── home/
    │   ├── library/
    │   ├── search/
    │   ├── playlist/
    │   └── settings/
    ├── player/
    │   ├── mini_player.dart
    │   ├── full_player_sheet.dart
    │   ├── player_controls.dart
    │   ├── album_art_widget.dart
    │   ├── lyrics_view.dart
    │   └── queue_panel.dart
    └── widgets/
        ├── song_tile.dart
        ├── album_card.dart
        ├── artist_card.dart
        ├── playlist_card.dart
        ├── wave_indicator.dart
        ├── glass_card.dart
        └── yt_badge.dart                ← "YT" source indicator
```

---

## 📋 pubspec.yaml

```yaml
name: octune
description: Deep-water themed music player — local files + YouTube Music
publish_to: none
version: 1.0.0+1

environment:
  sdk: ^3.7.0
  flutter: ">=3.29.0"

dependencies:
  flutter:
    sdk: flutter

  # State management
  flutter_riverpod: ^2.6.1
  riverpod_annotation: ^2.3.5

  # Navigation
  go_router: ^14.0.0

  # Audio playback
  just_audio: ^0.9.42
  audio_service: ^0.18.15
  just_audio_background: ^0.0.1-beta.14

  # ─── YouTube Music ──────────────────────────────
  youtube_explode_dart: ^2.3.6

  # Local database
  isar: ^3.1.8
  isar_flutter_libs: ^3.1.8
  path_provider: ^2.1.4

  # Media scanning (local files)
  on_audio_query: ^2.9.0
  permission_handler: ^11.3.1

  # UI
  cached_network_image: ^3.4.1
  palette_generator: ^0.3.3
  blur: ^3.1.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^4.0.0
  riverpod_generator: ^2.4.3
  build_runner: ^2.4.13
  isar_generator: ^3.1.8

flutter:
  uses-material-design: true
  fonts:
    - family: Syne
      fonts:
        - asset: assets/fonts/Syne-Regular.ttf
        - asset: assets/fonts/Syne-Bold.ttf
          weight: 700
        - asset: assets/fonts/Syne-ExtraBold.ttf
          weight: 800
    - family: DMSans
      fonts:
        - asset: assets/fonts/DMSans-Light.ttf
          weight: 300
        - asset: assets/fonts/DMSans-Regular.ttf
          weight: 400
        - asset: assets/fonts/DMSans-Medium.ttf
          weight: 500
```

---

## 🎵 YouTube Music Integration Architecture

### How It Works (youtube_explode_dart)
`youtube_explode_dart` reverse-engineers YouTube's internal API (same approach OuterTune uses via innertube). No API key required. No auth required for anonymous playback. It:
1. Searches YouTube for music videos / tracks by query
2. Fetches video metadata (title, artist from description, thumbnail)
3. Resolves a direct audio stream URL (audio-only manifest, `StreamManifest`)
4. Returns a URL that `just_audio` can play directly as a `UrlAudioSource`

### Unified Song Model
```dart
// lib/data/models/song.dart

enum SongSource { local, youtube }

class Song {
  final String   id;           // local: file path hash | YT: videoId
  final String   title;
  final String   artist;
  final String   album;
  final Duration duration;
  final SongSource source;

  // Local only
  final String?  localPath;

  // YouTube only
  final String?  youtubeId;    // e.g. "dQw4w9WgXcQ"
  final String?  thumbnailUrl; // YouTube thumbnail URL

  // Shared
  final String?  artworkPath;  // local cached artwork

  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.source,
    this.localPath,
    this.youtubeId,
    this.thumbnailUrl,
    this.artworkPath,
  });

  bool get isLocal   => source == SongSource.local;
  bool get isYoutube => source == SongSource.youtube;
}
```

### YtMusicClient
```dart
// lib/data/youtube/yt_music_client.dart

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YtMusicClient {
  final _yt = YoutubeExplode();

  /// Search YouTube for music tracks matching [query].
  /// Returns lightweight YtSong models (no stream resolved yet).
  Future<List<YtSong>> search(String query) async {
    final results = await _yt.search.search(query);
    return results
        .whereType<Video>()
        .map((v) => YtSong(
              videoId:      v.id.value,
              title:        v.title,
              artist:       v.author,
              duration:     v.duration ?? Duration.zero,
              thumbnailUrl: v.thumbnails.highResUrl,
            ))
        .toList();
  }

  /// Resolve a playable audio-only stream URL for [videoId].
  /// Call this ONLY when the user taps play — not during search.
  Future<String> resolveStreamUrl(String videoId) async {
    final manifest = await _yt.videos.streamsClient.getManifest(videoId);
    final stream   = manifest.audioOnly.withHighestBitrate();
    return stream.url.toString();
  }

  void dispose() => _yt.close();
}
```

### Stream Resolution Flow
```
User taps a YouTube song
        │
        ▼
NowPlayingNotifier.playSong(song)
        │
        ▼
YtStreamRepo.resolveStreamUrl(song.youtubeId)
  → YtMusicClient._yt.videos.streamsClient.getManifest(videoId)
  → manifest.audioOnly.withHighestBitrate().url
        │
        ▼
AudioServiceHandler.playFromUri(streamUrl)
  → just_audio: AudioSource.uri(Uri.parse(streamUrl))
        │
        ▼
Background audio_service plays stream
```

**Important:** Resolve the stream URL lazily — only when the user taps play, not when building lists. Stream URLs from YouTube expire after ~6 hours; do not cache them in Isar.

### Search Provider
```dart
// lib/providers/search_provider.dart

@riverpod
class SearchNotifier extends _$SearchNotifier {
  @override
  AsyncValue<SearchResults> build() => const AsyncData(SearchResults.empty());

  Future<void> search(String query) async {
    if (query.isEmpty) {
      state = const AsyncData(SearchResults.empty());
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final localSongs  = await ref.read(songRepositoryProvider).search(query);
      final youtubeSongs = await ref.read(ytSearchRepoProvider).search(query);
      return SearchResults(local: localSongs, youtube: youtubeSongs);
    });
  }
}
```

---

## 🎨 ThemeData Template

```dart
ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: const ColorScheme.dark(
      surface:          AppColors.surface,
      surfaceContainer: AppColors.surfaceContainer,
      primary:          AppColors.raspberry,
      onPrimary:        Colors.white,
      secondary:        AppColors.midWater,
      onSecondary:      AppColors.brightLight,
      onSurface:        AppColors.brightLight,
      outline:          AppColors.shadowGrey,
    ),
    scaffoldBackgroundColor: AppColors.surface,
    cardTheme: CardThemeData(          // ← CardThemeData NOT CardTheme
      color: AppColors.deepWater,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface.withValues(alpha: 0.96),
      indicatorColor: AppColors.raspberry,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor:   AppColors.raspberry,
      inactiveTrackColor: AppColors.brightLight.withValues(alpha: 0.15),
      thumbColor:         Colors.white,
      thumbShape:         const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape:       SliderComponentShape.noOverlay,
      trackHeight:        4,
    ),
    fontFamily: 'DMSans',
  );
}
```

---

## 🔀 GoRouter

```dart
final router = GoRouter(
  initialLocation: '/home',
  routes: [
    ShellRoute(
      builder: (context, state, child) => AppShell(child: child),
      routes: [
        GoRoute(path: '/home',     builder: (_, __) => const HomePage()),
        GoRoute(path: '/library',  builder: (_, __) => const LibraryPage()),
        GoRoute(path: '/search',   builder: (_, __) => const SearchPage()),
        GoRoute(path: '/settings', builder: (_, __) => const SettingsPage()),
      ],
    ),
    GoRoute(path: '/playlist/:id', builder: (_, s) => PlaylistDetailPage(id: s.pathParameters['id']!)),
    GoRoute(path: '/album/:id',    builder: (_, s) => AlbumDetailPage(id: s.pathParameters['id']!)),
    GoRoute(path: '/artist/:id',   builder: (_, s) => ArtistDetailPage(id: s.pathParameters['id']!)),
  ],
);
```

`AppShell`:
```dart
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          child,
          const Align(
            alignment: Alignment.bottomCenter,
            child: MiniPlayer(),
          ),
        ],
      ),
      bottomNavigationBar: const OctunNavBar(),
    );
  }
}
```

---

## 🎵 Audio Architecture

### AudioServiceHandler
- Extends `BaseAudioHandler` from `audio_service`
- Wraps `just_audio`'s `AudioPlayer`
- For YouTube songs: resolves stream URL via `YtMusicClient.resolveStreamUrl()` before calling `player.setUrl()`
- For local songs: calls `player.setFilePath(song.localPath!)`
- Implements: `play / pause / stop / seek / skipToNext / skipToPrevious / setShuffleMode / setRepeatMode`

### NowPlayingNotifier State
```dart
class NowPlayingState {
  final Song?      song;
  final Duration   position;
  final Duration   total;
  final bool       isPlaying;
  final bool       isShuffled;
  final RepeatMode repeat;
  final bool       isLoadingStream;  // true while resolving YT stream URL
}
```

---

## 🗄 Isar Schemas

```dart
@collection
class SongEntity {
  Id     id          = Isar.autoIncrement;
  @Index(type: IndexType.value)
  late String title;
  late String artist;
  late String album;
  late String path;        // absolute file path (local only)
  late int    duration;    // milliseconds
  late int    dateAdded;   // epoch ms
  String?     artworkPath;
  int         playCount   = 0;
  bool        isFavorite  = false;
}

// YouTube search results are NOT persisted in Isar.
// Only user-saved YT songs (downloaded or added to playlist) get a SongEntity.
```

---

## 📱 AndroidManifest.xml Requirements

```xml
<uses-permission android:name="android.permission.READ_MEDIA_AUDIO"/>
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"
    android:maxSdkVersion="32"/>
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
```

---

## 🧩 Widget Conventions

```dart
// ConsumerWidget for anything that reads providers
class SongTile extends ConsumerWidget {
  const SongTile({super.key, required this.song, this.onTap});
  final Song song;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nowPlaying = ref.watch(nowPlayingProvider);
    final isPlaying  = nowPlaying.song?.id == song.id;
    // Use AppColors.* and Theme.of(context).textTheme.* only
    // Show YtBadge() if song.isYoutube
  }
}

// ConsumerStatefulWidget ONLY when AnimationController is needed locally
// ref.read(provider.notifier) for actions
// ref.watch(provider)         for state
```

---

## 🏗 Build Phases

```
Phase 1 — Foundation
  [ ] pubspec.yaml + folder structure + fonts
  [ ] AppColors, AppTheme
  [ ] GoRouter + AppShell + NavigationBar
  [ ] Empty placeholder pages

Phase 2 — Local Data Layer
  [ ] Isar schemas + AppDatabase
  [ ] on_audio_query MediaStore scan
  [ ] SongRepository (local)
  [ ] Riverpod StreamProviders from Isar

Phase 3 — Playback Core
  [ ] AudioServiceHandler (just_audio + audio_service)
  [ ] Local file playback wired up
  [ ] AudioQueueManager + NowPlayingNotifier
  [ ] Permission flow (READ_MEDIA_AUDIO)

Phase 4 — Library UI
  [ ] LibraryPage + TabBar
  [ ] SongTile, AlbumCard, ArtistCard, WaveIndicator

Phase 5 — Player UI
  [ ] MiniPlayer
  [ ] FullPlayerSheet + AlbumArtWidget (glow animation)
  [ ] PlayerControls wired to AudioServiceHandler

Phase 6 — YouTube Music
  [ ] YtMusicClient (youtube_explode_dart)
  [ ] YtSearchRepo + YtStreamRepo
  [ ] SearchPage: local + YT unified results
  [ ] Stream URL resolution on play tap
  [ ] YtBadge widget on YT song rows
  [ ] isLoadingStream state in NowPlaying

Phase 7 — Home Screen
  [ ] Recently played, Quick picks, Continue listening

Phase 8 — Playlists
  [ ] PlaylistDetailPage + ReorderableListView
  [ ] Create / edit / delete playlist

Phase 9 — Lyrics
  [ ] LRC parser + LyricsSyncService
  [ ] LyricsView auto-scroll + active line

Phase 10 — Polish
  [ ] Dynamic color from album art (palette_generator)
  [ ] Audio effects (EQ, pitch, speed)
  [ ] Settings page
  [ ] App icon + splash screen
```

---

## 🚫 Rejection Checklist

If Cursor generates any of these → **reject and re-prompt**:

| ❌ Wrong | ✅ Correct |
|---|---|
| `.withOpacity(0.5)` | `.withValues(alpha: 0.5)` |
| `CardTheme(...)` | `CardThemeData(...)` |
| `WillPopScope` | `PopScope(canPop: ..., onPopInvokedWithResult: ...)` |
| `headline6` / `bodyText1` | `titleLarge` / `bodyLarge` |
| `RaisedButton` / `FlatButton` | `FilledButton` / `TextButton` |
| `ChangeNotifierProvider` | `@riverpod` code-gen |
| Hardcoded `Color(0xFF...)` in widget | `AppColors.*` |
| `useMaterial3: false` | `useMaterial3: true` |
| Caching YT stream URL in Isar | Never cache stream URLs — resolve lazily |
| Resolving YT stream on search | Resolve ONLY on play tap |
| `provider:` package | `flutter_riverpod:` only |
