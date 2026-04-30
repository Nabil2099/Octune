class YoutubeLinkParseResult {
  const YoutubeLinkParseResult({required this.isYoutubeUrl, this.videoId});

  final bool isYoutubeUrl;
  final String? videoId;
}

final _youtubeVideoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

YoutubeLinkParseResult parseYoutubeVideoLink(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    return const YoutubeLinkParseResult(isYoutubeUrl: false);
  }

  final uri = _tryParseUri(trimmed);
  if (uri == null || uri.host.isEmpty) {
    return const YoutubeLinkParseResult(isYoutubeUrl: false);
  }

  final host = uri.host.toLowerCase();
  if (!_isYoutubeHost(host)) {
    return const YoutubeLinkParseResult(isYoutubeUrl: false);
  }

  final id = _videoIdFromUri(uri);
  return YoutubeLinkParseResult(
    isYoutubeUrl: true,
    videoId: id != null && _youtubeVideoIdPattern.hasMatch(id) ? id : null,
  );
}

String? extractYoutubeVideoId(String input) {
  return parseYoutubeVideoLink(input).videoId;
}

Uri? _tryParseUri(String input) {
  final parsed = Uri.tryParse(input);
  if (parsed != null && parsed.host.isNotEmpty) return parsed;

  if (!input.contains('://')) {
    return Uri.tryParse('https://$input');
  }

  return null;
}

bool _isYoutubeHost(String host) {
  return host == 'youtu.be' ||
      host == 'youtube.com' ||
      host == 'music.youtube.com' ||
      host == 'm.youtube.com' ||
      host == 'www.youtube.com';
}

String? _videoIdFromUri(Uri uri) {
  if (uri.host.toLowerCase() == 'youtu.be') {
    return _firstPathSegment(uri);
  }

  final queryId = uri.queryParameters['v'];
  if (queryId != null && queryId.isNotEmpty) return queryId;

  final segments = uri.pathSegments;
  if (segments.length >= 2 &&
      (segments.first == 'shorts' || segments.first == 'embed')) {
    return segments[1];
  }

  return null;
}

String? _firstPathSegment(Uri uri) {
  return uri.pathSegments.isEmpty ? null : uri.pathSegments.first;
}
