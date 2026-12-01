import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../config/detection_config.dart';
import '../../config/rental_config.dart';
import '../../models/rental.dart';
import '../../state/detection_controller.dart';
import '../../state/rental_controller.dart';
import '../../state/tutorial_controller.dart';
import '../common/app_surfaces.dart';
import '../onboarding/tutorial_targets.dart';
import 'return_summary_screen.dart';

/// レンタサイクルの貸し出しと返却(モック)。
///
/// 自転車とは連携できないため、ロック解除もボタンを押したことにして進める。
class RentalScreen extends StatelessWidget {
  const RentalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rental = context.watch<RentalController>();

    return Scaffold(
      appBar: AppBar(title: const Text('レンタサイクル')),
      body: rental.isRiding
          ? _RidingView(rental: rental)
          : _PortList(rental: rental),
    );
  }
}

// ---- 借りる前 ------------------------------------------------------

class _PortList extends StatelessWidget {
  const _PortList({required this.rental});

  final RentalController rental;

  @override
  Widget build(BuildContext context) {
    // 位置が届くたびに描き直す。RentalController だけを見ていると、
    // 画面が先にできて最初の位置が後から来たとき「現在地を取得中…」のまま止まる。
    context.select<DetectionController, DateTime?>((d) => d.lastFix?.timestamp);
    final ports = rental.nearbyPorts();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _PointsHeader(),
        const SizedBox(height: 14),
        const MockNotice(),
        const SizedBox(height: 10),
        const _PriceNote(),
        const SizedBox(height: 20),
        const _SectionHeader('近くのポート'),
        if (ports.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('現在地を取得中…')),
          )
        else
          for (final (i, entry) in ports.indexed)
            _PortTile(
              key: i == 0 ? TutorialTargets.firstPort : null,
              port: entry.port,
              distance: entry.distance,
              onRent: () => _confirmRent(context, entry.port),
            ),
      ],
    );
  }

  Future<void> _confirmRent(BuildContext context, RentalPort port) async {
    final tutorial = context.read<TutorialController?>();
    tutorial?.onRentSheetOpened();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      // 説明が増えても収まるよう、中身の高さに合わせて伸ばす(小さい画面ではスクロール)。
      isScrollControlled: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              port.name,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '${RentalConfig.fareUnit.inMinutes}分 ${RentalConfig.farePerUnitYen}円',
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 14),
            const _PriceNote(),
            const SizedBox(height: 10),
            const Text(
              '体験用の見本なので、実際の料金はかかりません。',
              style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: TutorialTargets.unlockButton,
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.lock_open),
              label: const Text('ロックを解除して借りる'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) {
      tutorial?.onRentSheetClosed();
      return;
    }

    rental.rent(port);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${port.name} で借りました')));
  }
}

/// ポートが見本であることの説明。
///
/// ★ ポートや貸し出しはこのアプリの主張ではないので、作り込まずに見本だと明かす。
///   「モック」という言葉を知らない人もいるので、言い換えて説明する。
class MockNotice extends StatelessWidget {
  const MockNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: AppColors.info, size: 20),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'ポートと自転車は体験用の見本です',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => _explain(context),
            child: const Text('くわしく'),
          ),
        ],
      ),
    );
  }

  void _explain(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => const Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '体験用の見本(モック)について',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 12),
            Text(
              'このアプリが伝えたいのは「一時停止を守ると得をする」しくみです。'
              'そのため、レンタサイクルの部分は本物そっくりの見本(モック)で代わりにしています。',
              style: TextStyle(fontSize: 14.5, height: 1.6),
            ),
            SizedBox(height: 10),
            Text(
              '・ポートは、いまいる場所のすぐそばに自動で置いています\n'
              '・本物の自転車のロックは開きません\n'
              '・料金はかからず、表示される金額は計算の見本です',
              style: TextStyle(
                fontSize: 14,
                height: 1.7,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 割引のルール。借りる前に必ず見せる。
class _PriceNote extends StatelessWidget {
  const _PriceNote();

  @override
  Widget build(BuildContext context) {
    final rate = (RentalConfig.discountCapRate * 100).round();
    final yenPerStop = DetectionConfig.pointsPerStop * RentalConfig.yenPerPoint;
    final cooldownMinutes = DetectionConfig.signCooldown.inMinutes;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_offer_outlined,
                color: AppColors.brandButton,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '一時停止を守るたびに $yenPerStop円引き\n'
                  '（料金の$rate%まで。超えた分はポイントで持ち越し）',
                  style: const TextStyle(fontSize: 13.5, height: 1.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // ★ 同じ標識で止まり直してポイントを稼げないようにするクールタイム。
          //   知らないと「止まったのにポイントが増えない」と感じるので、借りる前に伝える。
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.hourglass_bottom, color: AppColors.brandButton),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '同じ標識でポイントがもらえるのは$cooldownMinutes分に1回まで\n'
                  '（続けて止まり直しても、すぐには増えません）',
                  style: const TextStyle(fontSize: 13.5, height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PortTile extends StatelessWidget {
  const _PortTile({
    super.key,
    required this.port,
    required this.distance,
    required this.onRent,
  });

  final RentalPort port;
  final double distance;
  final VoidCallback onRent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.mint,
              child: Icon(Icons.pedal_bike, color: AppColors.brandButton),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    port.name,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatDistance(distance)} ・ 空き ${port.bikesAvailable}台',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(onPressed: onRent, child: const Text('借りる')),
          ],
        ),
      ),
    );
  }
}

/// 上部の保有ポイント。参考デザインの緑のグラデーションの面。
class _PointsHeader extends StatelessWidget {
  const _PointsHeader();

  @override
  Widget build(BuildContext context) {
    final store = context.select<DetectionController, (int, int)>(
      (d) => (d.pointStore.totalPoints, d.pointStore.sessionStopCount),
    );
    final sessionPoints = store.$2 * DetectionConfig.pointsPerStop;

    return GradientCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '保有ポイント',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${store.$1}',
                        style: const TextStyle(fontSize: 36),
                      ),
                      const TextSpan(
                        text: ' pt',
                        style: TextStyle(fontSize: 18),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                '今回の一時停止',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '+$sessionPoints pt',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---- 乗っている間 --------------------------------------------------

class _RidingView extends StatelessWidget {
  const _RidingView({required this.rental});

  final RentalController rental;

  @override
  Widget build(BuildContext context) {
    final encountered = rental.passes.length;
    final cap = RentalReceipt.capFor(rental.currentFareYen);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GradientCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${rental.from!.name} から利用中',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                formatElapsed(rental.elapsed),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                '現在の料金 ${rental.currentFareYen}円',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                label: '一時停止',
                value: '${rental.stoppedCount} / $encountered か所',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                label: '割引の見込み',
                value: '−${rental.discountPreviewYen}円',
                caption: '上限 $cap円',
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          key: TutorialTargets.returnButton,
          onPressed: () => _chooseReturnPort(context),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('返却する'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
      ],
    );
  }

  Future<void> _chooseReturnPort(BuildContext context) async {
    final ports = rental.nearbyPorts();
    final tutorial = context.read<TutorialController?>();
    tutorial?.onReturnSheetOpened();
    final port = await showModalBottomSheet<RentalPort>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'どのポートに返しますか？',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
            for (final (i, entry) in ports.indexed)
              ListTile(
                key: i == 0 ? TutorialTargets.firstReturnPort : null,
                leading: const Icon(
                  Icons.local_parking,
                  color: AppColors.brand,
                ),
                title: Text(entry.port.name),
                subtitle: Text(formatDistance(entry.distance)),
                onTap: () => Navigator.pop(context, entry.port),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (port == null || !context.mounted) {
      tutorial?.onReturnSheetClosed();
      return;
    }

    final receipt = rental.finish(port);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ReturnSummaryScreen(receipt: receipt),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, this.caption});

  final String label;
  final String value;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      radius: 20,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          if (caption != null)
            Text(
              caption!,
              style: const TextStyle(fontSize: 12, color: AppColors.textFaint),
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
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: AppColors.textMuted,
      ),
    ),
  );
}

String formatDistance(double meters) => meters < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(1)} km';

String formatElapsed(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}
