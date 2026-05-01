import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../widgets/song_artwork.dart';

class AlbumArtWidget extends StatefulWidget {
  const AlbumArtWidget({
    super.key,
    required this.title,
    this.imageUrl,
    required this.isYoutube,
  });

  final String title;
  final String? imageUrl;
  final bool isYoutube;

  @override
  State<AlbumArtWidget> createState() => _AlbumArtWidgetState();
}

class _AlbumArtWidgetState extends State<AlbumArtWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final glow = 20 + (_controller.value * 16);
        final colorScheme = Theme.of(context).colorScheme;
        return Container(
          width: 304,
          height: 304,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(alpha: 0.26),
                blurRadius: glow,
                spreadRadius: 2,
                offset: const Offset(0, 10),
              ),
            ],
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colorScheme.primary.withValues(alpha: 0.34),
                AppColors.deepWater,
              ],
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SongArtwork(
              imageUrl: widget.imageUrl,
              isYoutube: widget.isYoutube,
              size: 304,
              borderRadius: 28,
              fallbackColor: Colors.transparent,
              iconSize: 72,
            ),
          ),
        );
      },
    );
  }
}
