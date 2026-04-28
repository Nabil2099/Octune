import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:palette_generator/palette_generator.dart';

import '../../data/models/song.dart';
import '../../data/youtube/api_client.dart';
import '../theme/app_colors.dart';
import 'media_url_helper.dart';

Future<Color> extractDominantColor(Song? song, {ApiClient? client}) async {
  if (song == null) return AppColors.raspberry;

  ImageProvider? provider;
  if (song.thumbnailUrl != null) {
    final safeUrl =
        client == null
            ? song.thumbnailUrl
            : safeThumbnailUrl(song.thumbnailUrl, client);
    if (safeUrl != null) provider = NetworkImage(safeUrl);
  } else if (song.artworkPath != null && !kIsWeb) {
    provider = FileImage(File(song.artworkPath!));
  }

  if (provider == null) return AppColors.raspberry;

  try {
    final palette = await PaletteGenerator.fromImageProvider(provider);
    return palette.dominantColor?.color ?? AppColors.raspberry;
  } catch (_) {
    return AppColors.raspberry;
  }
}
