import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../providers/song_provider.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(songSyncProvider.notifier).syncDeviceLibrary();
    });

    Future<void>.delayed(const Duration(milliseconds: 2300), () {
      if (mounted) {
        context.go('/home');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.surface, AppColors.deepWater],
          ),
        ),
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final bob = math.sin(t * math.pi * 2) * 10;
              final turn = math.sin(t * math.pi * 2) * 0.015;

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 270,
                    height: 270,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(270, 270),
                          painter: _TentacleWavePainter(progress: t),
                        ),
                        Transform.translate(
                          offset: Offset(0, bob),
                          child: Transform.rotate(
                            angle: turn,
                            child: Container(
                              width: 190,
                              height: 190,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(44),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.raspberry.withValues(
                                      alpha: 0.22,
                                    ),
                                    blurRadius: 28,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Image.asset(
                                'assets/images/octune_icon.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Octune',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      color: AppColors.brightLight,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Deep-water rhythm loading...',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.brightLight.withValues(alpha: 0.82),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TentacleWavePainter extends CustomPainter {
  _TentacleWavePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..color = AppColors.raspberry.withValues(alpha: 0.58);

    final center = Offset(size.width / 2, size.height / 2);
    final radius = 78.0;

    for (var i = 0; i < 6; i++) {
      final angle = (i / 6) * math.pi * 2 + (progress * math.pi * 2 * 0.45);
      final start = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );

      final c1 = Offset(
        start.dx + math.cos(angle + 0.8) * 30,
        start.dy + math.sin(angle + 0.8) * 30,
      );
      final c2 = Offset(
        start.dx + math.cos(angle - 0.8) * 45,
        start.dy + math.sin(angle - 0.8) * 45,
      );
      final end = Offset(
        start.dx + math.cos(angle) * 58,
        start.dy + math.sin(angle) * 58,
      );

      final path =
          Path()
            ..moveTo(start.dx, start.dy)
            ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TentacleWavePainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
