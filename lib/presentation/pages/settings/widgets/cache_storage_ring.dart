import 'dart:math' as math;

import 'package:flutter/material.dart';

class CacheStorageRing extends StatelessWidget {
  const CacheStorageRing({
    super.key,
    required this.bytes,
    required this.maxBytes,
  });

  final int bytes;
  final int maxBytes;

  @override
  Widget build(BuildContext context) {
    final double percent =
        maxBytes > 0 ? (bytes / maxBytes).clamp(0.0, 1.0) : 0.0;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Column(
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _StorageRingPainter(
                      percent: percent,
                      activeColor: colorScheme.primary,
                      trackColor: colorScheme.onSurface.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${(percent * 100).toStringAsFixed(1)}%',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text('Limit Used', style: theme.textTheme.labelSmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _StorageRingPainter extends CustomPainter {
  _StorageRingPainter({
    required this.percent,
    required this.activeColor,
    required this.trackColor,
  });

  final double percent;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 12.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = trackColor;

    canvas.drawCircle(center, radius, trackPaint);

    final activePaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            colors: [activeColor.withValues(alpha: 0.72), activeColor],
            stops: const [0.0, 1.0],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * percent,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _StorageRingPainter oldDelegate) {
    return oldDelegate.percent != percent ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor;
  }
}
