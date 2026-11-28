import '../../../data/models/lyrics.dart';

sealed class LyricsEvent {
  const LyricsEvent();
}

final class LyricsRequested extends LyricsEvent {
  const LyricsRequested(this.request, {this.forceRefresh = false});
  final LyricsRequest request;
  final bool forceRefresh;
}

final class LyricsCacheStatsRequested extends LyricsEvent {
  const LyricsCacheStatsRequested();
}

final class LyricsCacheCleared extends LyricsEvent {
  const LyricsCacheCleared();
}
