import 'package:flutter/foundation.dart';

import '../../data/models/song.dart';
import '../../data/youtube/api_client.dart';

String? safeThumbnailUrl(String? url, ApiClient client) {
  if (url == null || url.isEmpty) return null;
  final displayUrl = highQualityThumbnailUrl(url);
  if (!kIsWeb || !_isGoogleArtworkUrl(displayUrl)) return displayUrl;
  return client.backendUrl('/thumbnail', queryParameters: {'url': displayUrl});
}

String highQualityThumbnailUrl(String url, {int size = 640}) {
  if (!_isGoogleArtworkUrl(url)) return url;
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host == 'i.ytimg.com') return url;

  final upgraded = url
      .replaceFirst(RegExp(r'=w\d+-h\d+'), '=w$size-h$size')
      .replaceFirst(RegExp(r'=s\d+'), '=s$size');
  return upgraded;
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
