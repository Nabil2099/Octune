import 'package:flutter/foundation.dart';

import '../../data/models/song.dart';
import '../../data/youtube/api_client.dart';

String? safeThumbnailUrl(String? url, ApiClient client) {
  if (url == null || url.isEmpty) return null;
  if (!kIsWeb || !_isGoogleArtworkUrl(url)) return url;
  return client.backendUrl('/thumbnail', queryParameters: {'url': url});
}

Uri? safeArtUri(Song song, ApiClient client) {
  if (song.artworkPath != null && !kIsWeb) {
    return Uri.file(song.artworkPath!);
  }

  final thumbnail = safeThumbnailUrl(song.thumbnailUrl, client);
  if (thumbnail == null) return null;
  return Uri.parse(thumbnail);
}

bool _isGoogleArtworkUrl(String url) {
  final uri = Uri.tryParse(url);
  final host = uri?.host;
  return host == 'lh3.googleusercontent.com' ||
      host == 'yt3.googleusercontent.com' ||
      host == 'yt3.ggpht.com' ||
      host == 'i.ytimg.com';
}
