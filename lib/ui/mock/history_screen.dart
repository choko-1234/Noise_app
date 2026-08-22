import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/point_store.dart';
import '../../state/detection_controller.dart';

/// ポイント履歴。このセッションで実際に検知した分に、
/// 見栄え用のダミーデータを混ぜて表示する(モック)。
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  static final _mockEntries = <MockHistoryEntry>[
    MockHistoryEntry(
      placeName: '福岡市西区 姪浜駅南',
      points: 10,
      at: DateTime(2026, 8, 8, 18, 42),
    ),
    MockHistoryEntry(
      placeName: '福岡市西区 生の松原 3丁目',
      points: 10,
      at: DateTime(2026, 8, 8, 8, 15),
    ),
    MockHistoryEntry(
      placeName: '福岡市西区 今宿東 1丁目',
      points: 10,
      at: DateTime(2026, 8, 7, 19, 3),
    ),
    MockHistoryEntry(
      placeName: '福岡市西区 石丸 4丁目',
      points: 10,
      at: DateTime(2026, 8, 7, 8, 22),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DetectionController>();
    final live = controller.pointStore.history;

    return Scaffold(
      appBar: AppBar(title: const Text('ポイント履歴')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SummaryCard(
            totalPoints: controller.pointStore.totalPoints,
            sessionCount: controller.pointStore.sessionStopCount,
          ),
          const SizedBox(height: 20),
          if (live.isNotEmpty) ...[
            const _SectionHeader('このセッション'),
            for (final award in live)
              _HistoryTile(
                title: signDisplayName(
                  controller.repository!.signs[award.signId],
                ),
                subtitle: _formatTime(award.at),
                points: award.points,
                highlighted: true,
              ),
            const SizedBox(height: 20),
          ],
          const _SectionHeader('これまでの記録'),
          for (final entry in _mockEntries)
            _HistoryTile(
              title: entry.placeName,
              subtitle: _formatTime(entry.at),
              points: entry.points,
              highlighted: false,
            ),
        ],
      ),
    );
  }

  static String _formatTime(DateTime t) =>
      '${t.month}月${t.day}日 ${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.totalPoints, required this.sessionCount});

  final int totalPoints;
  final int sessionCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.brand, AppColors.brandDeep],
        ),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('保有ポイント',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 4),
              Text(
                '$totalPoints pt',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text('今回の一時停止',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 4),
              Text(
                '$sessionCount 回',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 4),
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

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.title,
    required this.subtitle,
    required this.points,
    required this.highlighted,
  });

  final String title;
  final String subtitle;
  final int points;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: highlighted ? AppColors.brandPale : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: highlighted ? AppColors.brandBorder : AppColors.border,
        ),
      ),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              highlighted ? AppColors.brand : AppColors.fill,
          child: Icon(
            Icons.pedal_bike,
            size: 20,
            color: highlighted ? Colors.white : AppColors.textMuted,
          ),
        ),
        title: Text(title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: Text(
          '+$points pt',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.brand,
          ),
        ),
      ),
    );
  }
}
