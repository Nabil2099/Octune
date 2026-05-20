import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../local/database/mixtape_feedback_entity.dart';
import '../models/discovery.dart';
import '../models/discovery_context.dart';
import '../models/song.dart';
import '../youtube/api_client.dart';

part 'discovery_repository.g.dart';

class DiscoveryRepository {
  const DiscoveryRepository(this._client);

  final ApiClient _client;

  Future<DiscoveryResponse> discover({
    required DiscoveryMode mode,
    required List<Song> seeds,
    required List<MixtapeFeedbackEntity> feedback,
    DiscoveryContext? context,
    List<String> excludeIds = const [],
    Map<String, Object?> filters = const {},
    int limit = 18,
  }) async {
    final payload = {
      'mode': mode.apiValue,
      'seeds': seeds.map(_songToJson).toList(),
      'feedback': feedback.map(_feedbackToJson).toList(),
      'exclude_ids': excludeIds,
      'limit': limit,
      'filters': filters,
    };
    if (context != null && !context.isEmpty) {
      payload['context'] = context.toJson();
    }

    final data = await _client.post('/discovery', data: payload);
    return _responseFromJson(data as Map<String, dynamic>);
  }

  DiscoveryResponse _responseFromJson(Map<String, dynamic> json) {
    final sections = json['sections'] as List<dynamic>? ?? const [];
    return DiscoveryResponse(
      model: json['model'] as String? ?? '',
      mode: DiscoveryMode.fromApi(json['mode'] as String? ?? 'mixtape'),
      sections:
          sections.map((section) {
            final map = section as Map<String, dynamic>;
            final items = map['items'] as List<dynamic>? ?? const [];
            return DiscoverySection(
              id: map['id'] as String? ?? '',
              title: map['title'] as String? ?? 'Discovery',
              subtitle: map['subtitle'] as String?,
              items:
                  items.map((item) {
                    final itemMap = item as Map<String, dynamic>;
                    return DiscoveryItem(
                      song: _songFromJson(
                        itemMap['song'] as Map<String, dynamic>,
                      ),
                      score: (itemMap['score'] as num?)?.toDouble() ?? 0,
                      reason: itemMap['reason'] as String? ?? 'Discovery match',
                      sourceSeedId: itemMap['source_seed_id'] as String?,
                      badges:
                          (itemMap['badges'] as List<dynamic>? ?? const [])
                              .whereType<String>()
                              .toList(),
                      explanation:
                          (itemMap['explanation'] as Map<String, dynamic>?)
                              ?.cast<String, Object?>() ??
                          const {},
                    );
                  }).toList(),
            );
          }).toList(),
    );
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
DiscoveryRepository discoveryRepository(Ref ref) {
  return DiscoveryRepository(ref.watch(apiClientProvider));
}
