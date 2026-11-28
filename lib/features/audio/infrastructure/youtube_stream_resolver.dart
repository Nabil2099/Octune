import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

const _invidiousUrl = String.fromEnvironment(
  'OCTUNE_INVIDIOUS_URL',
  defaultValue: 'https://yt.chocolatemoo53.com',
);
const _requestTimeout = Duration(seconds: 6);
final _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

class ResolvedYoutubeAudio {
  const ResolvedYoutubeAudio(this.uri, this.extension, this.bitrate);

  final Uri uri;
  final String extension;
  final int bitrate;
}

class YoutubeStreamResolver {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: _requestTimeout,
      receiveTimeout: _requestTimeout,
    ),
  );

  Future<ResolvedYoutubeAudio> resolve(String videoId) async {
    if (!_videoIdPattern.hasMatch(videoId)) {
      throw const FormatException('Invalid YouTube video ID.');
    }

    final preferMp4 =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    if (!kIsWeb) {
      final youtube = YoutubeExplode();
      try {
        final manifest = await youtube.videos.streams
            .getManifest(videoId)
            .timeout(const Duration(seconds: 12));
        final candidates = manifest.audioOnly.map(
          (stream) => ResolvedYoutubeAudio(
            stream.url,
            stream.container == StreamContainer.mp4
                ? 'm4a'
                : stream.container.name,
            stream.bitrate.bitsPerSecond,
          ),
        );
        final selected = _select(candidates, preferMp4: preferMp4);
        if (selected != null) return selected;
      } catch (error) {
        _logFailure('YouTube', error);
      } finally {
        youtube.close();
      }
    }

    try {
      final base = Uri.parse(_invidiousUrl);
      final endpoint = base
          .resolve('/api/v1/videos/$videoId')
          .replace(queryParameters: {'fields': 'adaptiveFormats'});
      final response = await _dio.getUri<Map<String, dynamic>>(endpoint);
      final formats = response.data?['adaptiveFormats'];
      if (formats is List) {
        final candidates = formats.whereType<Map<String, dynamic>>().map(
          (format) => _invidiousAudio(base, format),
        );
        final selected = _select(
          candidates.whereType<ResolvedYoutubeAudio>(),
          preferMp4: preferMp4,
        );
        if (selected != null) return selected;
      }
    } catch (error) {
      _logFailure('Invidious', error);
    }

    throw StateError('Could not resolve audio for this YouTube track.');
  }

  ResolvedYoutubeAudio? _invidiousAudio(Uri base, Map<String, dynamic> format) {
    final type = format['type'];
    final url = format['url'];
    if (type is! String || url is! String || url.isEmpty) return null;

    final extension = switch (type.split(';').first.trim().toLowerCase()) {
      'audio/mp4' || 'audio/m4a' || 'audio/x-m4a' => 'm4a',
      'audio/webm' => 'webm',
      'audio/3gpp' => '3gpp',
      _ => null,
    };
    final parsedUrl = Uri.tryParse(url);
    if (extension == null || parsedUrl == null) return null;

    final bitrate = int.tryParse('${format['bitrate']}') ?? 0;
    return ResolvedYoutubeAudio(base.resolveUri(parsedUrl), extension, bitrate);
  }

  ResolvedYoutubeAudio? _select(
    Iterable<ResolvedYoutubeAudio> candidates, {
    required bool preferMp4,
  }) {
    ResolvedYoutubeAudio? best;
    ResolvedYoutubeAudio? bestMp4;
    for (final candidate in candidates) {
      if (candidate.uri.scheme != 'https' || candidate.uri.host.isEmpty) {
        continue;
      }
      if (best == null || candidate.bitrate > best.bitrate) best = candidate;
      if (candidate.extension == 'm4a' &&
          (bestMp4 == null || candidate.bitrate > bestMp4.bitrate)) {
        bestMp4 = candidate;
      }
    }
    return preferMp4 ? bestMp4 ?? best : best;
  }

  void dispose() => _dio.close(force: true);

  void _logFailure(String provider, Object error) {
    if (kDebugMode) {
      debugPrint('[YoutubeStreamResolver] $provider: ${error.runtimeType}');
    }
  }
}
