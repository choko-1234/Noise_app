import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../data/point_store.dart';
import '../models/stop_sign.dart';
import 'common/app_surfaces.dart';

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
          color: AppColors.ink.withValues(alpha: 0.45 * fadeIn.value),
          alignment: Alignment.center,
          child: FadeTransition(
            opacity: fadeIn,
            child: Transform.scale(
              scale: 0.85 + 0.15 * pop.value.clamp(0.0, 1.2),
              child: SizedBox(
                width: 300,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    // カード本体。トロフィーが上にはみ出す分だけ下げる。
                    Padding(
                      padding: const EdgeInsets.only(top: 70),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(24, 84, 24, 24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x330F5132),
                              blurRadius: 40,
                              offset: Offset(0, 16),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              '一時停止ボーナス',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '+${widget.award.points}',
                                    style: const TextStyle(fontSize: 56),
                                  ),
                                  const TextSpan(
                                    text: ' pt',
                                    style: TextStyle(fontSize: 26),
                                  ),
                                ],
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: AppColors.brand,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '安全な運転、素晴らしいです！',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                            if (widget.sign != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                signDisplayName(widget.sign!),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.mint,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '合計 ${widget.totalPoints} pt',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brandButton,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // トロフィーと紙吹雪
                    SizedBox(
                      width: 240,
                      height: 160,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            size: const Size(240, 160),
                            painter: _BurstPainter(progress: burst.value),
                          ),
                          Transform.scale(
                            scale: 0.6 + 0.4 * pop.value.clamp(0.0, 1.4),
                            child: const AppIllustration(
                              asset: AppImages.trophy,
                              width: 140,
                              height: 140,
                              fallback: _TrophyFallback(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// トロフィーの絵が届くまでの代わり。金色のアイコンに光の輪。
class _TrophyFallback extends StatelessWidget {
  const _TrophyFallback();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const RadialGradient(
        colors: [Color(0xFFFFF4CC), Color(0x00FFF4CC)],
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.gold.withValues(alpha: 0.35),
          blurRadius: 36,
          spreadRadius: 2,
        ),
      ],
    ),
    child: const Icon(Icons.emoji_events, size: 104, color: AppColors.gold),
  );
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
      final distance = 60 + 50 * progress;
      final opacity = (1.0 - progress).clamp(0.0, 1.0);

      paint.color = _colors[i % _colors.length].withValues(alpha: opacity);

      final offset =
          center +
          Offset(math.cos(angle) * distance, math.sin(angle) * distance);
      final radius = 6.0 * (1.0 - progress * 0.6);
      canvas.drawCircle(offset, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
