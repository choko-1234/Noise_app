import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../data/point_store.dart';
import '../models/stop_sign.dart';

/// 停止成功時の演出。ここは多少作り込んでよい、とされている部分。
class PointAwardOverlay extends StatefulWidget {
  const PointAwardOverlay({
    super.key,
    required this.award,
    required this.sign,
    required this.totalPoints,
  });

  final PointAward award;
  final StopSign? sign;
  final int totalPoints;

  @override
  State<PointAwardOverlay> createState() => _PointAwardOverlayState();
}

class _PointAwardOverlayState extends State<PointAwardOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();

  @override
  void didUpdateWidget(PointAwardOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 別の獲得なら演出をやり直す。
    if (oldWidget.award.at != widget.award.at) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final burst = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.75, curve: Curves.easeOutCubic),
    );
    final pop = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.elasticOut),
    );
    final fadeIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.25, curve: Curves.easeOut),
    );

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          color: Colors.black.withValues(alpha: 0.55 * fadeIn.value),
          child: Center(
            child: FadeTransition(
              opacity: fadeIn,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 240,
                    height: 240,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(240, 240),
                          painter: _BurstPainter(progress: burst.value),
                        ),
                        Transform.scale(
                          scale: 0.6 + 0.4 * pop.value.clamp(0.0, 1.4),
                          child: Container(
                            width: 148,
                            height: 148,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppColors.brandLight,
                                  AppColors.brand
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.brandGlow,
                                  blurRadius: 40,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 52),
                                const SizedBox(height: 2),
                                Text(
                                  '+${widget.award.points}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                    height: 1.0,
                                  ),
                                ),
                                const Text(
                                  'pt',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    '一時停止できました！',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (widget.sign != null)
                    Text(
                      signDisplayName(widget.sign!),
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  const SizedBox(height: 18),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '合計 ${widget.totalPoints} pt',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 円形に飛び散る粒。追加パッケージを避けて自前で描く。
class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.progress});

  final double progress;
  static const int _count = 14;
  static const List<Color> _colors = AppColors.confetti;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < _count; i++) {
      final angle = (2 * math.pi / _count) * i - math.pi / 2;
      final distance = 74 + 44 * progress;
      final opacity = (1.0 - progress).clamp(0.0, 1.0);

      paint.color = _colors[i % _colors.length].withValues(alpha: opacity);

      final offset = center +
          Offset(math.cos(angle) * distance, math.sin(angle) * distance);
      final radius = 6.0 * (1.0 - progress * 0.6);
      canvas.drawCircle(offset, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
