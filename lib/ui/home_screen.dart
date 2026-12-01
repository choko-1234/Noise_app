import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_colors.dart';
import '../models/detection_state.dart';
import '../state/app_tab_controller.dart';
import '../state/detection_controller.dart';
import 'common/app_surfaces.dart';
import 'detection_map.dart';
import 'onboarding/tutorial_targets.dart';
import 'point_award_overlay.dart';
import 'status_card.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DetectionController>();

    return Scaffold(
      body: Stack(
        // 地図を全画面に広げる。expand を外すと Stack が
        // ステータスカードの高さまで縮み、地図も一緒に潰れる。
        fit: StackFit.expand,
        children: [
          if (controller.mapEnabled)
            DetectionMap(controller: controller)
          else
            const _MapFallback(),

          // ステータスカード(接近バナー・停止プログレスを含む)
          // Align で上端に寄せる。直接置くと expand で画面いっぱいに伸びる。
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: StatusCard(
                  key: TutorialTargets.statusCard,
                  controller: controller,
                ),
              ),
            ),
          ),

          // 下の札。押すと履歴へ。
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: Center(
              child: GestureDetector(
                onTap: () => context
                    .read<AppTabController>()
                    .select(AppTabController.history),
                child: const StatusPill(
                  label: '安全運転で、もっとポイントをゲット！',
                  icon: Icons.emoji_events,
                  color: AppColors.gold,
                ),
              ),
            ),
          ),

          // ポイント獲得の演出
          if (controller.isCelebratingAward && controller.lastAward != null)
            Positioned.fill(
              child: PointAwardOverlay(
                award: controller.lastAward!,
                sign: controller.lastAwardSign,
                totalPoints: controller.pointStore.totalPoints,
              ),
            ),
        ],
      ),
    );
  }
}

/// 会場のネットワークが使えないときのための、地図なし表示。
class _MapFallback extends StatelessWidget {
  const _MapFallback();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DetectionController>();
    final nearest = controller.nearestSign();

    return Container(
      color: AppColors.scrim,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              controller.uiState == DetectionUiState.scanning
                  ? Icons.radar
                  : Icons.report_problem_outlined,
              size: 92,
              color: Colors.white.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 20),
            Text(
              controller.uiState.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (nearest != null) ...[
              const SizedBox(height: 12),
              Text(
                '最寄りの標識まで ${nearest.distance.toStringAsFixed(1)} m',
                style: const TextStyle(color: Colors.white54, fontSize: 14),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
