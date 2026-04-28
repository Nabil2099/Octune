import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/song.dart';
import '../data/repositories/song_repository.dart';
import 'youtube_provider.dart';

part 'search_provider.g.dart';

class SearchResults {
  const SearchResults({required this.local, required this.youtube});

  final List<Song> local;
  final List<Song> youtube;

  List<Song> get combined => [...local, ...youtube];

  const SearchResults.empty() : local = const [], youtube = const [];
}

@riverpod
class SearchNotifier extends _$SearchNotifier {
  @override
  AsyncValue<SearchResults> build() => const AsyncData(SearchResults.empty());

  Future<void> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      state = const AsyncData(SearchResults.empty());
      return;
    }

    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final songRepo = await ref.read(songRepositoryProvider.future);
      final ytRepo = ref.read(ytSearchRepoProvider);

      final localSongs = await songRepo.search(q);
      final youtubeSongs = await ytRepo.search(q);
      return SearchResults(local: localSongs, youtube: youtubeSongs);
    });
  }
}
