import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../core/utils/youtube_link_parser.dart';
import '../data/models/song.dart';
import '../data/repositories/recent_search_repository.dart';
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
Future<SearchResults> runSearch(Ref ref, String query) async {
  final q = query.trim();
  if (q.isEmpty) return const SearchResults.empty();

  final ytRepo = ref.read(ytSearchRepoProvider);
  final link = parseYoutubeVideoLink(q);
  if (link.isYoutubeUrl) {
    final videoId = link.videoId;
    if (videoId == null) return const SearchResults.empty();
    final song = await ytRepo.track(videoId);
    return SearchResults(local: const [], youtube: [song]);
  }

  final songRepo = await ref.read(songRepositoryProvider.future);

  final results = await Future.wait<List<Song>>([
    songRepo.search(q),
    ytRepo.search(q),
  ]);
  final youtube = results[1];
  unawaited(
    ref
        .read(ytStreamRepoProvider)
        .prefetchStreamUrls(
          youtube
              .map((song) => song.youtubeId ?? song.id)
              .where((id) => id.isNotEmpty)
              .take(5)
              .toList(),
        ),
  );
  return SearchResults(local: results[0], youtube: youtube);
}

enum SearchScope { main, playlistAdd }

@riverpod
class SearchNotifier extends _$SearchNotifier {
  @override
  AsyncValue<SearchResults> build(SearchScope scope) {
    return const AsyncData(SearchResults.empty());
  }

  Future<void> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      state = const AsyncData(SearchResults.empty());
      return;
    }

    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final results = await ref.read(runSearchProvider(q).future);
      if (scope == SearchScope.main && !parseYoutubeVideoLink(q).isYoutubeUrl) {
        await ref.read(recentSearchRepositoryProvider).add(q);
      }
      return results;
    });
  }
}
