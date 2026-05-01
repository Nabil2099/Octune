import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/media_url_helper.dart';
import '../../data/youtube/api_client.dart';

class SongArtwork extends ConsumerStatefulWidget {
  const SongArtwork({
    super.key,
    this.imageUrl,
    required this.isYoutube,
    this.size = 48,
    this.borderRadius = 8,
    this.iconSize,
    this.fallbackColor,
  });

  final String? imageUrl;
  final bool isYoutube;
  final double size;
  final double borderRadius;
  final double? iconSize;
  final Color? fallbackColor;

  @override
  ConsumerState<SongArtwork> createState() => _SongArtworkState();
}

class _SongArtworkState extends ConsumerState<SongArtwork> {
  bool _useProxy = false;

  @override
  void didUpdateWidget(covariant SongArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _useProxy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rawUrl = widget.imageUrl;
    final hasImage = rawUrl != null && rawUrl.isNotEmpty;
    final client = ref.watch(apiClientProvider);
    final imageUrl =
        hasImage
            ? (_useProxy
                ? client.backendUrl(
                  '/thumbnail',
                  queryParameters: {'url': rawUrl},
                )
                : safeThumbnailUrl(rawUrl, client))
            : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: SizedBox.square(
          dimension: widget.size,
          child:
              hasImage
                  ? CachedNetworkImage(
                    imageUrl: imageUrl!,
                    fit: BoxFit.cover,
                    fadeInDuration: Duration.zero,
                    fadeOutDuration: Duration.zero,
                    placeholder: (_, _) => _fallback(),
                    errorWidget: (_, _, _) {
                      if (kIsWeb && !_useProxy) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) setState(() => _useProxy = true);
                        });
                      }
                      return _fallback();
                    },
                  )
                  : _fallback(),
        ),
      ),
    );
  }

  Widget _fallback() {
    return Container(
      color: widget.fallbackColor ?? AppColors.surfaceHigh,
      child: Icon(
        widget.isYoutube
            ? Icons.smart_display_rounded
            : Icons.music_note_rounded,
        color: Theme.of(context).colorScheme.primary,
        size: widget.iconSize ?? widget.size * 0.5,
      ),
    );
  }
}
