import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../config/detection_config.dart';
import '../state/detection_controller.dart';

/// 実地でのしきい値調整とデモの保険を兼ねたパネル。
///
/// 生の数値をすべて出すことと、コーン判定の2つの解釈を並べて見せることが目的。
class DebugPanel extends StatelessWidget {
  const DebugPanel({super.key, required this.controller});

  final DetectionController controller;

  @override
  Widget build(BuildContext context) {
    final fix = controller.lastFix;
    final nearest = controller.nearestSign();

    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.3,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          _section('位置'),
          _row('供給元', controller.sourceKind == LocationSourceKind.gps
              ? 'GPS'
              : 'シミュレータ (${controller.simulator.index}/${controller.simulator.sampleCount})'),
          _row('緯度経度', fix == null
              ? '—'
              : '${fix.lat.toStringAsFixed(7)}, ${fix.lon.toStringAsFixed(7)}'),
          _row(
            '速度 (GPS)',
            fix?.speedMps == null
                ? '—'
                : '${fix!.speedMps!.toStringAsFixed(2)} m/s'
                    '${fix.hasValidSpeed ? '' : '  ← 無効値。停止扱いにしない'}',
            warn: fix != null && !fix.hasValidSpeed,
          ),
          _row('水平精度', fix?.accuracyMeters == null
              ? '—'
              : '${fix!.accuracyMeters!.toStringAsFixed(1)} m'),

          const SizedBox(height: 14),
          _section('加速度(補助判定)'),
          _row('利用可否', controller.accelAvailable ? '利用可' : '利用不可(主判定のみで動作)',
              warn: !controller.accelAvailable),
          _row('サンプル数', '${controller.accelSampleCount}'),
          _row(
            '分散',
            controller.accelVariance == null
                ? '— (サンプル不足)'
                : controller.accelVariance!.toStringAsFixed(4),
          ),
          _row('しきい値', '≤ ${DetectionConfig.accelVarianceThreshold}'),

          const SizedBox(height: 14),
          _section('最近傍の標識'),
          if (nearest == null)
            _row('—', 'データなし')
          else ...[
            _row('標識ID', '#${nearest.sign.id}'),
            _row('距離', '${nearest.distance.toStringAsFixed(1)} m'
                '  (半径 ${DetectionConfig.coneRadiusMeters.toStringAsFixed(0)} m)'),
            _row('方向ベクトル方位', '${nearest.sign.dirBearingDeg.toStringAsFixed(0)}°'),
            _row('進むべき向き', '${nearest.sign.travelBearingDeg.toStringAsFixed(0)}°'),
            _row('角度誤差(上流方式)', '${nearest.angleError.toStringAsFixed(1)}°'
                '  (許容 ±${DetectionConfig.coneHalfAngleDeg.toStringAsFixed(0)}°)'),
          ],

          const SizedBox(height: 14),
          _section('コーン判定 — 2つの解釈'),
          _interpretationRow(
            '上流ベクトル方式(採用)',
            controller.activeCone != null,
            controller.activeCone?.angleErrorDeg,
            isActive: DetectionConfig.coneUsesUpstreamVector,
          ),
          _interpretationRow(
            '当初仕様どおり',
            controller.specCone != null,
            controller.specCone?.angleErrorDeg,
            isActive: !DetectionConfig.coneUsesUpstreamVector,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '実データでは方向座標が上流(ライダーが来る側)を指すため、'
              '2つの解釈は約180°ずれる。実地で検知しない場合は '
              'DetectionConfig.coneUsesUpstreamVector を疑うこと。',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.45),
            ),
          ),

          const SizedBox(height: 14),
          _section('停止判定'),
          _row('状態', controller.uiState.name),
          _row('進捗', '${(controller.stopProgress * 100).toStringAsFixed(0)} %'),
          _row('残り', '${(controller.stopRemaining.inMilliseconds / 1000).toStringAsFixed(1)} s'
              '  (必要 ${DetectionConfig.stopHoldDuration.inSeconds} s)'),
          _row('速度しきい値', '≤ ${DetectionConfig.stopSpeedThresholdMps} m/s'),

          const SizedBox(height: 20),
          _section('操作'),
          const SizedBox(height: 8),
          SegmentedButton<LocationSourceKind>(
            segments: const [
              ButtonSegment(
                value: LocationSourceKind.simulator,
                label: Text('シミュレータ'),
                icon: Icon(Icons.play_circle_outline, size: 18),
              ),
              ButtonSegment(
                value: LocationSourceKind.gps,
                label: Text('実GPS'),
                icon: Icon(Icons.satellite_alt, size: 18),
              ),
            ],
            selected: {controller.sourceKind},
            onSelectionChanged: (s) => controller.setSource(s.first),
          ),

          if (controller.sourceKind == LocationSourceKind.simulator) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => controller.simulator.restart(),
                  icon: const Icon(Icons.replay, size: 18),
                  label: const Text('最初から'),
                ),
                const SizedBox(width: 10),
                for (final rate in [1.0, 2.0, 4.0])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('×${rate.toStringAsFixed(0)}'),
                      selected: controller.simulator.speedMultiplier == rate,
                      onSelected: (_) =>
                          controller.simulator.speedMultiplier = rate,
                    ),
                  ),
              ],
            ),
          ],

          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: controller.debugForceSuccess,
                  icon: const Icon(Icons.celebration, size: 18),
                  label: const Text('停止成功を再現'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: controller.debugResetAwards,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: const Text('ポイント初期化'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: controller.toggleMap,
            icon: Icon(controller.mapEnabled ? Icons.map_outlined : Icons.map,
                size: 18),
            label: Text(controller.mapEnabled ? '地図を隠す(通信不良時)' : '地図を表示'),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: AppColors.textMuted,
          ),
        ),
      );

  Widget _row(String label, String value, {bool warn = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 130,
              child: Text(label,
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 12.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w600,
                  color: warn ? AppColors.warning : null,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _interpretationRow(String label, bool hit, double? angleError,
      {required bool isActive}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            hit ? Icons.check_circle : Icons.remove_circle_outline,
            size: 17,
            color: hit ? AppColors.brand : AppColors.textFaint,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          Text(
            hit ? '内 (${angleError!.toStringAsFixed(1)}°)' : '外',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: hit ? AppColors.brand : AppColors.textFaint,
            ),
          ),
        ],
      ),
    );
  }
}
