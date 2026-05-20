import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

import '../../data/models/song.dart';
import '../../data/youtube/api_client.dart';
import '../theme/app_colors.dart';
import 'media_url_helper.dart';

final Map<String, Color> _dominantColorCache = {};
final Map<String, Future<Color>> _dominantColorFutureCache = {};

Future<Color> extractDominantColor(Song? song, {ApiClient? client}) async {
  if (song == null) return AppColors.raspberry;

  ImageProvider? provider;
  String? cacheKey;
  if (song.thumbnailUrl != null) {
    final safeUrl =
        client == null
            ? highQualityThumbnailUrl(song.thumbnailUrl!)
            : safeThumbnailUrl(song.thumbnailUrl, client);
    if (safeUrl != null) {
      cacheKey = 'thumb:$safeUrl';
      provider = NetworkImage(safeUrl);
    }
  } else if (song.artworkPath != null && !kIsWeb) {
    cacheKey = 'file:${song.artworkPath}';
    provider = FileImage(File(song.artworkPath!));
  }

  if (provider == null) return AppColors.raspberry;
  final cached = cacheKey == null ? null : _dominantColorCache[cacheKey];
  if (cached != null) {
    return cached;
  }
  final pending = cacheKey == null ? null : _dominantColorFutureCache[cacheKey];
  if (pending != null) return pending;

  final future = _extractAndCacheDominantColor(provider, cacheKey);
  if (cacheKey != null) {
    _dominantColorFutureCache[cacheKey] = future;
    future.whenComplete(() => _dominantColorFutureCache.remove(cacheKey));
  }
  return future;
}

Future<Color> _extractAndCacheDominantColor(
  ImageProvider provider,
  String? cacheKey,
) async {
  final watch = Stopwatch()..start();
  try {
    final palette = await PaletteGenerator.fromImageProvider(provider);
    final color = palette.dominantColor?.color ?? AppColors.raspberry;
    if (cacheKey != null) _dominantColorCache[cacheKey] = color;
    _debugLog(
      'cache_miss key=$cacheKey duration=${watch.elapsedMilliseconds}ms',
    );
    return color;
  } catch (error) {
    if (cacheKey != null) _dominantColorCache[cacheKey] = AppColors.raspberry;
    _debugLog(
      'failed key=$cacheKey duration=${watch.elapsedMilliseconds}ms error=$error',
    );
    return AppColors.raspberry;
  }
}

@visibleForTesting
void clearDominantColorCaches() {
  _dominantColorCache.clear();
  _dominantColorFutureCache.clear();
}

void _debugLog(String message) {
  if (kDebugMode) debugPrint('[ArtworkColor] $message');
}
