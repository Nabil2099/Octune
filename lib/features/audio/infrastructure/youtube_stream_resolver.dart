import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import 'youtube_clients.dart';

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

/// Fetches the audio candidates for [videoId] using one client set.
typedef AudioCandidateFetcher =
    Future<List<ResolvedYoutubeAudio>> Function(
      String videoId,
      YoutubeClientSet clientSet,
    );

/// Returns true when [uri] answers a tiny ranged request with 200 or 206.
typedef StreamUrlValidator = Future<bool> Function(Uri uri);

class YoutubeStreamResolver {
  YoutubeStreamResolver({
    AudioCandidateFetcher? fetchCandidates,
    StreamUrlValidator? validateUrl,
    List<YoutubeClientSet>? clientChain,
  }) : _fetchCandidates = fetchCandidates ?? _fetchWithYoutubeExplode,
       _clientChain = clientChain ?? youtubeClientChain {
    _validateUrl = validateUrl ?? _validateWithRangeRequest;
  }

  final AudioCandidateFetcher _fetchCandidates;
  final List<YoutubeClientSet> _clientChain;
  late final StreamUrlValidator _validateUrl;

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
    final failures = <String>[];
    if (!kIsWeb) {
      for (final clientSet in _clientChain) {
        try {
          final candidates = await _fetchCandidates(videoId, clientSet);
          final ordered = _ordered(candidates, preferMp4: preferMp4);
          if (ordered.isEmpty) {
            failures.add('${clientSet.name}:no-audio');
            continue;
          }
          // Try the best two URLs from this client before moving on.
          for (final candidate in ordered.take(2)) {
            if (await _validateUrl(candidate.uri)) return candidate;
          }
          failures.add('${clientSet.name}:unplayable-url');
        } catch (error) {
          failures.add('${clientSet.name}:${error.runtimeType}');
          _logFailure('YouTube/${clientSet.name}', error);
        }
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
      failures.add('invidious:${error.runtimeType}');
      _logFailure('Invidious', error);
    }

    throw StateError(
      'Could not resolve audio for this YouTube track '
      '(${failures.join(', ')}).',
    );
  }

  static Future<List<ResolvedYoutubeAudio>> _fetchWithYoutubeExplode(
    String videoId,
    YoutubeClientSet clientSet,
  ) async {
    final youtube = YoutubeExplode();
    try {
      final manifest = await youtube.videos.streams
          .getManifest(videoId, ytClients: clientSet.clients)
          .timeout(const Duration(seconds: 12));
      return manifest.audioOnly
          .map(
            (stream) => ResolvedYoutubeAudio(
              stream.url,
              stream.container == StreamContainer.mp4
                  ? 'm4a'
                  : stream.container.name,
              stream.bitrate.bitsPerSecond,
            ),
          )
          .toList();
    } finally {
      youtube.close();
    }
  }

  Future<bool> _validateWithRangeRequest(Uri uri) async {
    try {
      final response = await _dio.getUri<dynamic>(
        uri,
        options: Options(
          headers: const {'range': 'bytes=0-1'},
          responseType: ResponseType.bytes,
          validateStatus: (_) => true,
        ),
      );
      final status = response.statusCode;
      return status == 200 || status == 206;
    } catch (_) {
      return false;
    }
  }

  /// Candidates sorted best first: preferred container, then bitrate.
  List<ResolvedYoutubeAudio> _ordered(
    Iterable<ResolvedYoutubeAudio> candidates, {
    required bool preferMp4,
  }) {
    final usable =
        candidates
            .where((c) => c.uri.scheme == 'https' && c.uri.host.isNotEmpty)
            .toList()
          ..sort((a, b) {
            if (preferMp4) {
              final aMp4 = a.extension == 'm4a';
              final bMp4 = b.extension == 'm4a';
              if (aMp4 != bMp4) return aMp4 ? -1 : 1;
            }
            return b.bitrate.compareTo(a.bitrate);
          });
    return usable;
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
