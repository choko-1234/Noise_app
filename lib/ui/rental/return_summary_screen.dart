import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../config/rental_config.dart';
import '../../models/rental.dart';
import '../../state/detection_controller.dart';
import '../common/app_surfaces.dart';
import '../onboarding/tutorial_targets.dart';
import 'rental_screen.dart' show formatElapsed;

/// 返却時の一時停止レポート。
///
/// ★ 主役は「止まれた数」と「今回の割引」。止まれなかった分は
///   「無視した」「失った」とは言わず、「あと何か所でさらに何円」と添えるだけにする。
///   GPS の見落としで止まったのに数えられないことがあるため、責める言い方をしない。
class ReturnSummaryScreen extends StatelessWidget {
  const ReturnSummaryScreen({super.key, required this.receipt});

  final RentalReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final r = receipt;
    final mapEnabled = context.read<DetectionController>().mapEnabled;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('返却完了'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, color: AppColors.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${r.to.name} ・ ${formatElapsed(r.duration)} 利用',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _StopScoreCard(key: TutorialTargets.summaryCard, receipt: r),
          const SizedBox(height: 12),
          if (r.missedOpportunityYen > 0) ...[
            _MissedOpportunity(receipt: r),
            const SizedBox(height: 12),
          ],
          if (r.carriedOverPoints > 0) ...[
            _Note(
              icon: Icons.savings_outlined,
              color: AppColors.info,
              background: AppColors.infoPale,
              border: AppColors.infoBorder,
              text: '上限を超えた +${r.carriedOverPoints}pt は次回に持ち越し',
            ),
            const SizedBox(height: 12),
          ],
          if (r.missedCount > 0 && mapEnabled) ...[
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                '次は止まりたい場所',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            _MissedMap(passes: r.missedPasses),
            const SizedBox(height: 12),
          ],
          _PaymentCard(receipt: r),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }
}

class _StopScoreCard extends StatelessWidget {
  const _StopScoreCard({super.key, required this.receipt});

  final RentalReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final r = receipt;
    final rate = (RentalConfig.discountCapRate * 100).round();

    return GradientCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '一時停止',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 2),
          if (r.encounteredCount == 0)
            const Text(
              '今回のルートに一時停止の標識はありませんでした',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            )
          else ...[
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${r.stoppedCount}',
                    style: const TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text: ' / ${r.encounteredCount} か所',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: r.stoppedCount / r.encounteredCount,
                minHeight: 10,
                backgroundColor: Colors.white24,
                color: Colors.white,
              ),
            ),
            if (r.missedCount == 0) ...[
              const SizedBox(height: 10),
              const Text(
                '全部止まれました！',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
          const Divider(color: Colors.white24, height: 28),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Expanded(
                child: Text(
                  '今回の割引',
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
              Text(
                '−${r.discountYen}円',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '上限 ${r.capYen}円（料金の$rate%）',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissedOpportunity extends StatelessWidget {
  const _MissedOpportunity({required this.receipt});

  final RentalReceipt receipt;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.missedPale,
        border: Border.all(color: AppColors.missedBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.lightbulb_outline, color: AppColors.missed),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: 'あと${receipt.missedCount}か所止まれていたら\n'),
                  const TextSpan(text: 'さらに '),
                  TextSpan(
                    text: '−${receipt.missedOpportunityYen}円',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.missed,
                    ),
                  ),
                  const TextSpan(text: ' でした'),
                ],
              ),
              style: const TextStyle(fontSize: 15, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    required this.icon,
    required this.color,
    required this.background,
    required this.border,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final Color border;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14.5))),
        ],
      ),
    );
  }
}

/// 止まれなかった標識にピンを立てる。
class _MissedMap extends StatelessWidget {
  const _MissedMap({required this.passes});

  final List<PassEvent> passes;

  @override
  Widget build(BuildContext context) {
    final points = [for (final p in passes) LatLng(p.sign.lat, p.sign.lon)];
    // 同じ標識を2回通ると点が重なる。1点だけなら fit できないので中心に置く。
    final distinct = points.toSet().toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 200,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: distinct.first,
            initialZoom: 17,
            initialCameraFit: distinct.length > 1
                ? CameraFit.coordinates(
                    coordinates: distinct,
                    padding: const EdgeInsets.all(40),
                    maxZoom: 18,
                  )
                : null,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.stop_manner',
              errorTileCallback: (_, _, _) {},
            ),
            MarkerLayer(
              markers: [
                for (final p in distinct)
                  Marker(
                    point: p,
                    width: 40,
                    height: 40,
                    alignment: Alignment.topCenter,
                    child: const Icon(
                      Icons.location_on,
                      size: 40,
                      color: AppColors.missed,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.receipt});

  final RentalReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final r = receipt;

    return SoftCard(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const Expanded(
            child: Text(
              'お支払い',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          if (r.discountYen > 0) ...[
            Text(
              '${r.fareYen}円',
              style: const TextStyle(
                fontSize: 15,
                color: AppColors.textFaint,
                decoration: TextDecoration.lineThrough,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            '${r.payYen}円',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
