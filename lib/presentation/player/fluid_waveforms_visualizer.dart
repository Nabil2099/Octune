import 'dart:math' as math;
import 'package:flutter/material.dart';

class FluidWaveformsVisualizer extends StatefulWidget {
  const FluidWaveformsVisualizer({
    super.key,
    required this.isPlaying,
    required this.playbackSpeed,
  });

  final bool isPlaying;
  final double playbackSpeed;

  @override
  State<FluidWaveformsVisualizer> createState() =>
      _FluidWaveformsVisualizerState();
}

class _FluidWaveformsVisualizerState extends State<FluidWaveformsVisualizer>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  final List<_Ripple> _ripples = [];
  double _flowPhase = 0.0;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..addListener(() {
        final speedMultiplier = widget.isPlaying ? widget.playbackSpeed : 0.22;
        setState(() {
          _flowPhase += 0.048 * speedMultiplier;
          // Update ripple ages and remove expired ones
          for (var i = _ripples.length - 1; i >= 0; i--) {
            _ripples[i].age += 0.016;
            if (_ripples[i].age >= 1.0) {
              _ripples.removeAt(i);
            }
          }
        });
      });
    _animationController.repeat();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _addRipple(Offset localPosition) {
    if (_ripples.length > 8) {
      _ripples.removeAt(0);
    }
    setState(() {
      _ripples.add(_Ripple(position: localPosition));
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (details) => _addRipple(details.localPosition),
      child: CustomPaint(
        painter: _FluidWavePainter(
          isPlaying: widget.isPlaying,
          flowPhase: _flowPhase,
          ripples: List.unmodifiable(_ripples),
          primaryColor: Theme.of(context).colorScheme.primary,
          secondaryColor: Theme.of(context).colorScheme.secondary,
          tertiaryColor: Theme.of(context).colorScheme.tertiary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _Ripple {
  _Ripple({required this.position});
  final Offset position;
  double age = 0.0; // 0.0 to 1.0
}

class _FluidWavePainter extends CustomPainter {
  _FluidWavePainter({
    required this.isPlaying,
    required this.flowPhase,
    required this.ripples,
    required this.primaryColor,
    required this.secondaryColor,
    required this.tertiaryColor,
  });

  final bool isPlaying;
  final double flowPhase;
  final List<_Ripple> ripples;
  final Color primaryColor;
  final Color secondaryColor;
  final Color tertiaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final height = size.height;

    // Draw dark blue oceanic backplate
    final backgroundPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF040B14).withValues(alpha: 0.95),
          const Color(0xFF0A192F).withValues(alpha: 0.92),
          const Color(0xFF02060C).withValues(alpha: 0.98),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, backgroundPaint);

    // Draw three overlapping beautiful sine waves
    _drawWave(
      canvas: canvas,
      size: size,
      phase: flowPhase,
      amplitudeFactor: isPlaying ? 1.0 : 0.35,
      frequencyFactor: 1.2,
      heightOffset: height * 0.58,
      gradientColors: [
        primaryColor.withValues(alpha: 0.22),
        secondaryColor.withValues(alpha: 0.12),
      ],
    );

    _drawWave(
      canvas: canvas,
      size: size,
      phase: flowPhase * 1.35 + 1.8,
      amplitudeFactor: isPlaying ? 0.85 : 0.28,
      frequencyFactor: 0.85,
      heightOffset: height * 0.62,
      gradientColors: [
        tertiaryColor.withValues(alpha: 0.18),
        primaryColor.withValues(alpha: 0.08),
      ],
    );

    _drawWave(
      canvas: canvas,
      size: size,
      phase: flowPhase * 0.72 + 3.5,
      amplitudeFactor: isPlaying ? 1.15 : 0.42,
      frequencyFactor: 1.5,
      heightOffset: height * 0.65,
      gradientColors: [
        secondaryColor.withValues(alpha: 0.15),
        tertiaryColor.withValues(alpha: 0.05),
      ],
    );

    // Draw active dynamic touch ripples
    for (final ripple in ripples) {
      final progress = ripple.age;
      final opacity = 1.0 - progress;
      final radius = progress * 132.0;

      final ripplePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * (1.0 - progress)
        ..shader = RadialGradient(
          colors: [
            secondaryColor.withValues(alpha: opacity * 0.65),
            primaryColor.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromCircle(center: ripple.position, radius: radius),
        );

      canvas.drawCircle(ripple.position, radius, ripplePaint);
    }
  }

  void _drawWave({
    required Canvas canvas,
    required Size size,
    required double phase,
    required double amplitudeFactor,
    required double frequencyFactor,
    required double heightOffset,
    required List<Color> gradientColors,
  }) {
    final path = Path();
    final step = 2.0;

    path.moveTo(0, size.height);

    for (double x = 0; x <= size.width; x += step) {
      final angle = (x / size.width) * math.pi * 2 * frequencyFactor + phase;
      // Add multiple octaves of sine noise for dynamic fluid detail
      final sinY = math.sin(angle) * 36.0 * amplitudeFactor;
      final cosY = math.cos(angle * 2.2 + 0.8) * 14.0 * amplitudeFactor;
      final y = heightOffset + sinY + cosY;
      path.lineTo(x, y.clamp(0.0, size.height));
    }

    path.lineTo(size.width, size.height);
    path.close();

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: gradientColors,
      ).createShader(Offset.zero & size);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FluidWavePainter oldDelegate) {
    return oldDelegate.flowPhase != flowPhase ||
        oldDelegate.ripples.length != ripples.length ||
        oldDelegate.isPlaying != isPlaying;
  }
}
