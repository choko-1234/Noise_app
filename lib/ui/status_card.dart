import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_colors.dart';
import '../config/detection_config.dart';
import '../models/detection_state.dart';
import '../state/detection_controller.dart';
import '../state/rental_controller.dart';
import 'common/app_surfaces.dart';
import 'rental/rental_screen.dart' show formatElapsed;

/// 現在の検知状態を示すカード。地図の上に重ねる。
///
/// 接近バナーと停止プログレスもここに含める。
class StatusCard extends StatelessWidget {
  const StatusCard({super.key, required this.controller});

  final DetectionController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.uiState;
    final palette = _paletteFor(state);
    // テストなどで RentalController を置いていない画面でも組めるよう nullable で読む。
    final rental = context.watch<RentalController?>();

    final nearSign =
        state == DetectionUiState.approaching ||
        state == DetectionUiState.stopping ||
        state == DetectionUiState.success;

    return SoftCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StatusDot(
                      color: AppColors.brand,
                      pulsing: state != DetectionUiState.waiting,
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'リアルタイム監視中',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              _PointsBadge(points: controller.pointStore.totalPoints),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (nearSign) ...[
                Image.asset(AppImages.stopSign, width: 38, height: 38),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  state.label,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: nearSign ? palette.accent : AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          if (rental != null && rental.isRiding) ...[
            const SizedBox(height: 8),
            _RidingChip(rental: rental),
          ],
          if (state == DetectionUiState.approaching) ...[
            const SizedBox(height: 8),
            _ApproachDetail(controller: controller),
          ],
          if (state == DetectionUiState.stopping) ...[
            const SizedBox(height: 10),
            _StopProgress(controller: controller),
          ],
          if (state == DetectionUiState.success) ...[
            const SizedBox(height: 6),
            _SuccessDetail(controller: controller),
          ],
          if (state == DetectionUiState.scanning) ...[
            const SizedBox(height: 6),
            Text(
              _scanningHint(controller),
              style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
            ),
          ],
          if (controller.errorMessage != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    controller.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _scanningHint(DetectionController controller) {
    if (controller.sourceKind == LocationSourceKind.gps) {
      return '「止まれ」の標識の手前で3秒止まると、ポイントがたまります';
    }
    if (!controller.rideActive) {
      return 'デモ: 「借りる」から自転車を借りると走り出します';
    }
    return controller.simulator.isHolding
        ? 'デモの自転車は出発を待っています'
        : 'デモの自転車が走っています';
  }

  _Palette _paletteFor(DetectionUiState state) => switch (state) {
    DetectionUiState.waiting => const _Palette(AppColors.waiting),
    DetectionUiState.scanning => const _Palette(AppColors.scanning),
    DetectionUiState.approaching => const _Palette(AppColors.approaching),
    DetectionUiState.stopping => const _Palette(AppColors.stopping),
    DetectionUiState.success => const _Palette(AppColors.success),
  };
}

/// レンタル中であることと、ここまでの一時停止の結果。
class _RidingChip extends StatelessWidget {
  const _RidingChip({required this.rental});

  final RentalController rental;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.pedal_bike, size: 16, color: AppColors.brand),
          const SizedBox(width: 6),
          Text(
            'レンタル中 ${formatElapsed(rental.elapsed)}'
            '  ・ 一時停止 ${rental.stoppedCount}/${rental.passes.length}',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.brand,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 右上のポイント。緑のグラデーションの小さな札。
class _PointsBadge extends StatelessWidget {
  const _PointsBadge({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      gradient: const LinearGradient(
        colors: [Color(0xFF1FA67C), AppColors.brandDeep],
      ),
    ),
    child: Text(
      '$points pt',
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: Colors.white,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    ),
  );
}

class _Palette {
  const _Palette(this.accent);
  final Color accent;
}

class _ApproachDetail extends StatelessWidget {
  const _ApproachDetail({required this.controller});

  final DetectionController controller;

  @override
  Widget build(BuildContext context) {
    final cone = controller.activeCone;
    if (cone == null) return const SizedBox.shrink();

    return Row(
      children: [
        const Icon(Icons.straighten, size: 16, color: AppColors.approaching),
        const SizedBox(width: 6),
        Text(
          'あと ${cone.distanceMeters.toStringAsFixed(0)} m',
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        const Spacer(),
        Text(
          '標識の手前で3秒止まってください',
          style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

/// 停止成功時の補足。
///
/// クールダウン中は「成功したのにポイントが増えない」ように見えるので、
/// 理由と再取得までの残り時間を出す。
class _SuccessDetail extends StatelessWidget {
  const _SuccessDetail({required this.controller});

  final DetectionController controller;

  @override
  Widget build(BuildContext context) {
    final cooldown = controller.awardCooldownRemaining;

    if (cooldown == null) {
      return Text(
        '+${DetectionConfig.pointsPerStop} pt',
        style: const TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w900,
          color: AppColors.brand,
          height: 1.1,
        ),
      );
    }

    return Row(
      children: [
        Icon(Icons.hourglass_bottom, size: 15, color: AppColors.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            'この標識は あと${_format(cooldown)} でまたポイントになります',
            style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
        ),
      ],
    );
  }

  static String _format(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    if (minutes == 0) return '$seconds秒';
    return '$minutes分$seconds秒';
  }
}

class _StopProgress extends StatelessWidget {
  const _StopProgress({required this.controller});

  final DetectionController controller;

  @override
  Widget build(BuildContext context) {
    final seconds = controller.stopRemaining.inMilliseconds / 1000.0;

    return Row(
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(
                  value: controller.stopProgress,
                  strokeWidth: 5,
                  backgroundColor: AppColors.stopping.withValues(alpha: 0.15),
                  valueColor: const AlwaysStoppedAnimation(AppColors.stopping),
                ),
              ),
              Text(
                seconds.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.stopping,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'そのまま停止を続けてください',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _StatusDot extends StatefulWidget {
  const _StatusDot({required this.color, required this.pulsing});

  final Color color;
  final bool pulsing;

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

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
        final alpha = widget.pulsing ? 0.35 + 0.65 * _controller.value : 1.0;
        return Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: alpha),
          ),
        );
      },
    );
  }
}
