import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../state/detection_controller.dart';

/// ランキング画面(モック)。静的なダミーデータのみ。
class RankingScreen extends StatelessWidget {
  const RankingScreen({super.key});

  static const _entries = [
    ('たかもり', 1240, 1),
    ('K. Sato', 1105, 2),
    ('yuki_bike', 980, 3),
    ('のりお', 870, 4),
    ('MIZUKI', 812, 5),
    ('ハルカ', 744, 6),
    ('r_tanaka', 690, 7),
  ];

  @override
  Widget build(BuildContext context) {
    final myPoints = context.watch<DetectionController>().pointStore.totalPoints;

    return Scaffold(
      appBar: AppBar(title: const Text('ランキング')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: AppColors.infoPale,
              border: Border.all(color: AppColors.infoBorder),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: AppColors.info,
                  child: Text('12',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('あなた',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                      Text('福岡市西区 / 今週12位',
                          style: TextStyle(fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
                Text('$myPoints pt',
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.info)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.only(bottom: 8, left: 4),
            child: Text('今週のトップ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: AppColors.textMuted,
                )),
          ),
          for (final (name, points, rank) in _entries)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.border),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: switch (rank) {
                    1 => AppColors.medalGold,
                    2 => AppColors.medalSilver,
                    3 => AppColors.medalBronze,
                    _ => AppColors.fill,
                  },
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: rank <= 3 ? Colors.white : AppColors.textMuted,
                    ),
                  ),
                ),
                title: Text(name,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
                trailing: Text('$points pt',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
    );
  }
}
