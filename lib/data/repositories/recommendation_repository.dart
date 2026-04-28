import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../services/ml/recommendation_engine.dart';
import '../local/database/mixtape_feedback_entity.dart';
import '../models/song.dart';
import '../youtube/api_client.dart';

part 'recommendation_repository.g.dart';

class RecommendationRepository {
  const RecommendationRepository(this._client);

  final ApiClient _client;

  Future<List<Recommendation>> recommend({
    required List<Song> candidates,
    required List<Song> recentlyPlayed,
    int limit = 12,
  }) async {
    final data = await _client.post(
      '/recommendations',
      data: {
        'candidates': candidates.map(_songToJson).toList(),
        'recently_played': recentlyPlayed.map(_songToJson).toList(),
        'limit': limit,
      },
    );

    final items = data['recommendations'] as List<dynamic>? ?? const [];
    return items.map((item) {
      final map = item as Map<String, dynamic>;
      return Recommendation(
        song: _songFromJson(map['song'] as Map<String, dynamic>),
        score: (map['score'] as num?)?.toDouble() ?? 0,
        reason: map['reason'] as String? ?? 'ML recommendation',
      );
    }).toList();
  }

  Future<List<Recommendation>> mixtape({
    required List<Song> seeds,
    required List<MixtapeFeedbackEntity> feedback,
    int limit = 12,
  }) async {
    final data = await _client.post(
      '/mixtape',
      data: {
        'seeds': seeds.map(_songToJson).toList(),
        'feedback': feedback.map(_feedbackToJson).toList(),
        'limit': limit,
      },
    );

    final items = data['recommendations'] as List<dynamic>? ?? const [];
    return items.map((item) {
      final map = item as Map<String, dynamic>;
      return Recommendation(
        song: _songFromJson(map['song'] as Map<String, dynamic>),
        score: (map['score'] as num?)?.toDouble() ?? 0,
        reason: map['reason'] as String? ?? 'Mixtape match',
      );
    }).toList();
  }

  Map<String, Object?> _feedbackToJson(MixtapeFeedbackEntity feedback) {
    return {
      'youtube_id': feedback.youtubeId,
      'title': feedback.title,
      'artist': feedback.artist,
      'album': feedback.album,
      'liked': feedback.liked,
      'skipped_count': feedback.skippedCount,
    };
  }

  Map<String, Object?> _songToJson(Song song) {
    return {
      'id': song.id,
      'title': song.title,
      'artist': song.artist,
      'album': song.album,
      'duration_ms': song.duration.inMilliseconds,
      'source': song.source.name,
      'local_path': song.localPath,
      'youtube_id': song.youtubeId,
      'thumbnail_url': song.thumbnailUrl,
      'artwork_path': song.artworkPath,
      'is_favorite': song.isFavorite,
      'play_count': song.playCount,
    };
  }

  Song _songFromJson(Map<String, dynamic> json) {
    final source =
        json['source'] == SongSource.youtube.name
            ? SongSource.youtube
            : SongSource.local;

    return Song(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Unknown title',
      artist: json['artist'] as String? ?? 'Unknown artist',
      album: json['album'] as String? ?? 'Unknown album',
      duration: Duration(milliseconds: json['duration_ms'] as int? ?? 0),
      source: source,
      localPath: json['local_path'] as String?,
      youtubeId: json['youtube_id'] as String?,
      thumbnailUrl: json['thumbnail_url'] as String?,
      artworkPath: json['artwork_path'] as String?,
      isFavorite: json['is_favorite'] as bool? ?? false,
      playCount: json['play_count'] as int? ?? 0,
    );
  }
}

@riverpod
RecommendationRepository recommendationRepository(Ref ref) {
  return RecommendationRepository(ref.watch(apiClientProvider));
}
