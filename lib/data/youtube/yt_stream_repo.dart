import 'package:flutter/foundation.dart';

import '../models/song.dart';
import 'api_client.dart';

/// Resolves playable audio stream URLs from the backend.
class YtStreamRepo {
  final ApiClient _client;

  YtStreamRepo(this._client);

  /// Resolves a playable audio stream URL for the given YouTube [videoId].
  Future<String> resolveStreamUrl(String videoId) async {
    if (kIsWeb) {
      return webProxyUrl(videoId);
    }

    final data = await _client.get('/stream', queryParameters: {'id': videoId});
    return data['url'] as String;
  }

  String webProxyUrl(String videoId) {
    return _client.backendUrl('/audio/${Uri.encodeComponent(videoId)}');
  }

  void dispose() {}
}

/// Searches YouTube Music via the backend and returns [Song] results.
class YtSearchRepo {
  final ApiClient _client;

  YtSearchRepo(this._client);

  /// Searches YouTube for [query] and returns a list of [Song] results.
  Future<List<Song>> search(String query) async {
    final data = await _client.get('/search', queryParameters: {'q': query});
    final results = data['results'] as List<dynamic>;

    return results.map((item) {
      final durationStr = item['duration'] as String?;
      Duration duration = Duration.zero;
      if (durationStr != null && durationStr.contains(':')) {
        final parts = durationStr.split(':');
        if (parts.length == 2) {
          duration = Duration(
            minutes: int.tryParse(parts[0]) ?? 0,
            seconds: int.tryParse(parts[1]) ?? 0,
          );
        } else if (parts.length == 3) {
          duration = Duration(
            hours: int.tryParse(parts[0]) ?? 0,
            minutes: int.tryParse(parts[1]) ?? 0,
            seconds: int.tryParse(parts[2]) ?? 0,
          );
        }
      }

      return Song(
        id: item['id'] as String,
        title: item['title'] as String,
        artist: item['artist'] as String,
        album: 'YouTube',
        duration: duration,
        source: SongSource.youtube,
        youtubeId: item['id'] as String,
        thumbnailUrl: item['thumbnail'] as String?,
      );
    }).toList();
  }

  void dispose() {}
}
