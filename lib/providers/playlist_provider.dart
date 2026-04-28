import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/local/database/song_entity.dart';
import '../data/models/playlist.dart';
import '../data/models/song.dart';
import '../data/repositories/playlist_repository.dart';

part 'playlist_provider.g.dart';

class PlaylistScreenState {
  const PlaylistScreenState({required this.playlist, required this.songs});

  final Playlist playlist;
  final List<SongEntity> songs;
}

@riverpod
Stream<List<Playlist>> playlists(Ref ref) {
  final repo = ref.watch(playlistRepositoryProvider);
  return repo.watchAll();
}

@riverpod
Future<PlaylistScreenState?> playlistById(Ref ref, int id) async {
  final repo = ref.watch(playlistRepositoryProvider);
  final result = await repo.getById(id);
  if (result == null) return null;

  return PlaylistScreenState(playlist: result.playlist, songs: result.songs);
}

@riverpod
class PlaylistMutations extends _$PlaylistMutations {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<void> create(String name) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(playlistRepositoryProvider);
      await repo.create(name);
    });
  }

  Future<void> rename(int id, String name) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(playlistRepositoryProvider);
      await repo.rename(id, name);
    });
  }

  Future<void> delete(int id) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(playlistRepositoryProvider);
      await repo.delete(id);
    });
  }

  Future<void> addSong(int playlistId, int songId) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(playlistRepositoryProvider);
      await repo.addSong(playlistId, songId);
    });
  }

  /// Adds any song (local or YouTube) to a playlist.
  Future<void> addSongModel(int playlistId, Song song) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(playlistRepositoryProvider);
      await repo.addSongModel(playlistId, song);
    });
  }

  Future<void> removeSong(int playlistId, int songId) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(playlistRepositoryProvider);
      await repo.removeSong(playlistId, songId);
    });
  }

  Future<void> reorderSongs(int playlistId, List<int> orderedSongIds) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(playlistRepositoryProvider);
      await repo.reorderSongs(playlistId, orderedSongIds);
    });
  }
}
