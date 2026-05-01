import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/song.dart';
import '../data/repositories/song_repository.dart';
import 'smart_downloads_provider.dart';

part 'song_provider.g.dart';

@riverpod
Stream<List<Song>> localSongs(Ref ref) async* {
  final repository = await ref.watch(songRepositoryProvider.future);
  yield* repository.watchAllSongModels();
}

@riverpod
Stream<List<Song>> favoriteSongs(Ref ref) async* {
  final repository = await ref.watch(songRepositoryProvider.future);
  yield* repository.watchAllSongModels().map(
    (songs) => songs.where((s) => s.isFavorite).toList(),
  );
}

@riverpod
Future<List<Song>> songsByAlbum(Ref ref, String album) async {
  final repository = await ref.watch(songRepositoryProvider.future);
  return repository.songsByAlbum(album);
}

@riverpod
Future<List<Song>> songsByArtist(Ref ref, String artist) async {
  final repository = await ref.watch(songRepositoryProvider.future);
  return repository.songsByArtist(artist);
}

@Riverpod(keepAlive: true)
class SongSyncNotifier extends _$SongSyncNotifier {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<void> syncDeviceLibrary() async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() async {
      final repository = await ref.read(songRepositoryProvider.future);
      await repository.syncFromDevice();
    });
    if (!ref.mounted) return;
    state = result;
  }

  Future<void> toggleFavorite(Song song) async {
    final repository = await ref.read(songRepositoryProvider.future);
    final isFavorite = await repository.toggleFavorite(song);
    if (!ref.mounted) return;
    unawaited(
      ref
          .read(smartDownloadsProvider.notifier)
          .cacheFavoriteIfNeeded(song, isFavorite),
    );
  }
}
