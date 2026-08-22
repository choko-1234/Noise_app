import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../config/detection_config.dart';
import '../../state/detection_controller.dart';

/// 設定画面。効果音とバイブは実際に効く。それ以外の項目はモック。
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DetectionController>();

    return Scaffold(
      appBar: AppBar(title: const Text('設定')),
      body: ListView(
        children: [
          const _Header('通知'),
          SwitchListTile(
            title: const Text('バイブレーション'),
            subtitle: Text(
              'コーンに入っている間、'
              '${(DetectionConfig.conePulseInterval.inMilliseconds / 1000).toStringAsFixed(1)}'
              '秒おきに振動します',
            ),
            value: controller.vibrationEnabled,
            onChanged: (v) => controller.vibrationEnabled = v,
          ),
          SwitchListTile(
            title: const Text('効果音'),
            subtitle: const Text('一時停止に成功したときに鳴らします'),
            value: controller.soundEnabled,
            onChanged: (v) => controller.soundEnabled = v,
          ),

          const _Header('検知の設定'),
          _ReadOnlyTile(
            title: '検知半径',
            value: '${DetectionConfig.coneRadiusMeters.toStringAsFixed(0)} m',
          ),
          _ReadOnlyTile(
            title: 'コーンの角度',
            value: '±${DetectionConfig.coneHalfAngleDeg.toStringAsFixed(0)}°',
          ),
          _ReadOnlyTile(
            title: '停止とみなす速度',
            value: '${DetectionConfig.stopSpeedThresholdMps} m/s 以下',
          ),
          _ReadOnlyTile(
            title: '必要な停止時間',
            value: '${DetectionConfig.stopHoldDuration.inSeconds} 秒',
          ),
          _ReadOnlyTile(
            title: '同じ標識の再取得',
            value: '${DetectionConfig.signCooldown.inMinutes} 分後',
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              'プロトタイプでは、これらの値は lib/config/detection_config.dart で管理しています。',
              style: TextStyle(fontSize: 11.5, color: AppColors.textFaint),
            ),
          ),

          const _Header('アカウント'),
          const ListTile(
            leading: CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text('たかもり'),
            subtitle: Text('福岡市西区'),
            trailing: Icon(Icons.chevron_right),
          ),
          const ListTile(
            leading: Icon(Icons.card_giftcard_outlined),
            title: Text('ポイントを交換する'),
            trailing: Icon(Icons.chevron_right),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('このアプリについて'),
            trailing: Icon(Icons.chevron_right),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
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
}

class _ReadOnlyTile extends StatelessWidget {
  const _ReadOnlyTile({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        title: Text(title, style: const TextStyle(fontSize: 14)),
        trailing: Text(
          value,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      );
}
