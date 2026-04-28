import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/models/lyrics.dart';
import '../data/repositories/lyrics_repository.dart';

part 'lyrics_provider.g.dart';

@riverpod
Future<LyricsEntry> lyrics(Ref ref, LyricsRequest request) async {
  final repository = await ref.watch(lyricsRepositoryProvider.future);
  return repository.getLyrics(request);
}

@riverpod
int currentLyricLineIndex(
  Ref ref,
  List<SyncedLyricLine> lines,
  Duration position,
) {
  return lyricLineIndexForPosition(lines, position);
}
