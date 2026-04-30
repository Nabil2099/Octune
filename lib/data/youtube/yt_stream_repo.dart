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

    return results.map((item) => _songFromTrackJson(item as Map)).toList();
  }

  Future<Song> track(String videoId) async {
    final data = await _client.get('/track', queryParameters: {'id': videoId});
    return _songFromTrackJson(data as Map);
  }

  void dispose() {}
}

Song _songFromTrackJson(Map<dynamic, dynamic> item) {
  final id = item['id'] as String;
  return Song(
    id: id,
    title: item['title'] as String? ?? '',
    artist: item['artist'] as String? ?? 'Unknown',
    album: item['album'] as String? ?? 'YouTube',
    duration: _parseDuration(item['duration'] as String?),
    source: SongSource.youtube,
    youtubeId: id,
    thumbnailUrl: item['thumbnail'] as String?,
  );
}

Duration _parseDuration(String? durationStr) {
  if (durationStr == null || !durationStr.contains(':')) {
    return Duration.zero;
  }

  final parts = durationStr.split(':');
  if (parts.length == 2) {
    return Duration(
      minutes: int.tryParse(parts[0]) ?? 0,
      seconds: int.tryParse(parts[1]) ?? 0,
    );
  }
  if (parts.length == 3) {
    return Duration(
      hours: int.tryParse(parts[0]) ?? 0,
      minutes: int.tryParse(parts[1]) ?? 0,
      seconds: int.tryParse(parts[2]) ?? 0,
    );
  }

  return Duration.zero;
}
