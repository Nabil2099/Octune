import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/state/load_state.dart';
import '../../../data/models/smart_playlist.dart';
import '../../../data/models/song.dart';
import '../../../data/repositories/history_repository.dart';
import '../../../data/repositories/playlist_playback_state_repository.dart';
import '../../../data/repositories/song_repository.dart';
import '../../downloads/application/smart_downloads_bloc.dart';
import '../../downloads/application/smart_downloads_event.dart';
import 'library_event.dart';
import 'library_state.dart';

class LibraryBloc extends Bloc<LibraryEvent, LibraryState> {
  LibraryBloc(this._songs, this._history, this._playback, this._downloads)
    : super(const LibraryState()) {
    on<LibraryStarted>(_onStart);
    on<SmartPlaylistsRequested>((event, emit) async {
      final version = ++_smartPlaylistVersion;
      final result = await LoadState.capture(_smartPlaylists);
      if (!emit.isDone && version == _smartPlaylistVersion) {
        emit(state.copyWith(smartPlaylists: result));
      }
    });
    on<LibrarySortChanged>(
      (event, emit) => emit(state.copyWith(sort: event.option)),
    );
    on<DeviceLibrarySyncRequested>((event, emit) async {
      emit(state.copyWith(sync: const Loading()));
      final result = await LoadState.capture(_songs.syncFromDevice);
      if (!emit.isDone) emit(state.copyWith(sync: result));
    });
    on<FavoriteToggled>(
      (event, emit) => event.completeWith(() async {
        final favorite = await _songs.toggleFavorite(event.song);
        if (!_downloads.isClosed) {
          _downloads.add(CacheFavorite(event.song, favorite));
        }
      }),
      transformer: (events, mapper) => events.asyncExpand(mapper),
    );
  }

  final SongRepository _songs;
  final HistoryRepository _history;
  final PlaylistPlaybackStateRepository _playback;
  final SmartDownloadsBloc _downloads;
  int _smartPlaylistVersion = 0;

  Future<void> _onStart(
    LibraryStarted event,
    Emitter<LibraryState> emit,
  ) async {
    await Future.wait([
      emit.forEach(
        _songs.watchAllSongModels(),
        onData: (items) {
          add(const SmartPlaylistsRequested());
          return state.copyWith(
            songs: Loaded(List.unmodifiable(items)),
            favorites: Loaded(
              List.unmodifiable(items.where((song) => song.isFavorite)),
            ),
          );
        },
        onError:
            (error, stack) => state.copyWith(
              songs: LoadFailed(error, stack),
              favorites: LoadFailed(error, stack),
            ),
      ),
      emit.onEach(
        _history.watchRecentlyPlayed(limit: 20),
        onData: (_) => add(const SmartPlaylistsRequested()),
        onError:
            (error, stack) =>
                emit(state.copyWith(smartPlaylists: LoadFailed(error, stack))),
      ),
      emit.forEach(
        _playback.watch('favorites'),
        onData:
            (playback) => state.copyWith(favoritePlayback: Loaded(playback)),
        onError:
            (error, stack) =>
                state.copyWith(favoritePlayback: LoadFailed(error, stack)),
      ),
    ]);
  }

  Future<List<SmartPlaylist>> _smartPlaylists() async {
    final allSongs = await _songs.getAllSongs();
    final recentSongs = await _history.watchRecentlyPlayed(limit: 20).first;
    final stats = await _history.allTimeStats(topSongLimit: 100);
    final recentKeys = recentSongs.map(songIdentity).toSet();

    final mostPlayed =
        stats.topSongs
            .map((stat) => stat.song)
            .where(_dedupeByIdentity())
            .toList();

    return List.unmodifiable([
      SmartPlaylist(
        type: SmartPlaylistType.localSongs,
        songs: allSongs.where((song) => song.isLocal).toList(),
      ),
      SmartPlaylist(
        type: SmartPlaylistType.favorites,
        songs: allSongs.where((song) => song.isFavorite).toList(),
      ),
      SmartPlaylist(type: SmartPlaylistType.recentlyPlayed, songs: recentSongs),
      SmartPlaylist(type: SmartPlaylistType.mostPlayed, songs: mostPlayed),
      SmartPlaylist(
        type: SmartPlaylistType.downloaded,
        songs:
            allSongs
                .where((song) => song.cacheStatus == SongCacheStatus.cached)
                .toList(),
      ),
      SmartPlaylist(
        type: SmartPlaylistType.youtubeSongs,
        songs: allSongs.where((song) => song.isYoutube).toList(),
      ),
      SmartPlaylist(
        type: SmartPlaylistType.notRecentlyPlayed,
        songs:
            allSongs
                .where((song) => !recentKeys.contains(songIdentity(song)))
                .toList(),
      ),
    ]);
  }

  bool Function(Song) _dedupeByIdentity() {
    final seen = <String>{};
    return (song) => seen.add(songIdentity(song));
  }
}
