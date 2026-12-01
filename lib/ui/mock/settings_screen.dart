import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../config/detection_config.dart';
import '../../state/app_reset.dart';
import '../../state/app_tab_controller.dart';
import '../../state/detection_controller.dart';
import '../../state/onboarding_controller.dart';
import '../../state/tutorial_controller.dart';
import '../common/app_surfaces.dart';
import '../debug_panel.dart';

/// 設定画面。体験のしかた・チュートリアル・効果音とバイブ・ログアウトは実際に効く。
/// プロフィールのレベルはポイントから出す見本。
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DetectionController>();
    final isGps = controller.sourceKind == LocationSourceKind.gps;

    return Scaffold(
      body: AppBackground(
        child: Stack(
          children: [
            // 一番下に薄く街並み。
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 140,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.8,
                  child: AppIllustration(
                    asset: AppImages.skyline,
                    fit: BoxFit.fitWidth,
                    alignment: Alignment.bottomCenter,
                    fallback: CustomPaint(painter: _SkylinePainter()),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 150),
                children: [
                  const _ProfileHeader(),
                  const SizedBox(height: 16),
                  SoftCard(
                    color: AppColors.mint,
                    padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                    onTap: () => context.read<AppTabController>().select(
                      AppTabController.home,
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.brandButton,
                          child: Icon(Icons.eco, color: Colors.white, size: 20),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '今日も安全運転で\nポイントを貯めましょう！',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        Icon(Icons.chevron_right, color: AppColors.ink),
                      ],
                    ),
                  ),
                  const _Header('体験のしかた'),
                  _Group(
                    children: [
                      ListTile(
                        leading: Icon(
                          isGps
                              ? Icons.near_me_outlined
                              : Icons.play_circle_outline,
                        ),
                        title: const Text('モード'),
                        subtitle: Text(isGps ? '実際に走って体験する(GPS)' : 'デモで体験する'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _chooseMode(context),
                      ),
                      ListTile(
                        leading: const Icon(Icons.school_outlined),
                        title: const Text('チュートリアルをもう一度見る'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            context.read<TutorialController?>()?.start(),
                      ),
                    ],
                  ),
                  const _Header('通知設定'),
                  _Group(
                    children: [
                      SwitchListTile(
                        secondary: const Icon(Icons.vibration),
                        title: const Text('バイブレーション'),
                        subtitle: const Text('「止まれ」に近づいている間、振動で知らせます'),
                        value: controller.vibrationEnabled,
                        onChanged: (v) => controller.vibrationEnabled = v,
                      ),
                      SwitchListTile(
                        secondary: const Icon(Icons.notifications_none),
                        title: const Text('効果音'),
                        subtitle: const Text('一時停止に成功したときに鳴らします'),
                        value: controller.soundEnabled,
                        onChanged: (v) => controller.soundEnabled = v,
                      ),
                    ],
                  ),
                  const _Header('その他'),
                  _Group(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: const Text('アプリについて'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showAbout(context),
                      ),
                      ListTile(
                        leading: const Icon(Icons.logout),
                        title: const Text('ログアウト'),
                        subtitle: const Text('最初の画面に戻ります(デモ発表用)'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _confirmLogout(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const _DeveloperSection(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ログアウトしますか？'),
        content: const Text(
          'ポイント・履歴・借りている自転車・選んだモードがすべて消え、'
          '初めて開いたときの画面に戻ります。',
          style: TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('やめる'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ログアウト'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) await resetApp(context);
  }

  void _showAbout(BuildContext context) {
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
              'まなちゃり',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            SizedBox(height: 10),
            Text(
              '「止まれ」の標識の前で3秒止まるとポイントがたまり、'
              'レンタサイクルの料金が安くなるアプリです。'
              'ポートと自転車は体験用の見本(モック)です。',
              style: TextStyle(
                fontSize: 14.5,
                height: 1.7,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseMode(BuildContext context) async {
    final controller = context.read<DetectionController>();
    final onboarding = context.read<OnboardingController>();
    final messenger = ScaffoldMessenger.of(context);

    final kind = await showModalBottomSheet<LocationSourceKind>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (kind, icon, title, subtitle) in const [
              (
                LocationSourceKind.simulator,
                Icons.play_circle_outline,
                'デモで体験する',
                'デモの自転車が地図の上を自動で走ります',
              ),
              (
                LocationSourceKind.gps,
                Icons.near_me_outlined,
                '実際に走って体験する',
                'スマホの位置情報(GPS)を使います',
              ),
            ])
              ListTile(
                leading: Icon(icon, color: AppColors.brand),
                title: Text(title),
                subtitle: Text(subtitle),
                trailing: controller.sourceKind == kind
                    ? const Icon(Icons.check, color: AppColors.brand)
                    : null,
                onTap: () => Navigator.pop(context, kind),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (kind == null || kind == controller.sourceKind) return;

    await controller.setSource(kind);
    final error = controller.errorMessage;
    if (kind == LocationSourceKind.gps && error != null) {
      await controller.setSource(LocationSourceKind.simulator);
      messenger.showSnackBar(
        SnackBar(content: Text('位置情報が使えないため、デモのままにしました($error)')),
      );
      return;
    }
    await onboarding.saveMode(kind);
  }
}

/// 開発・発表準備のための項目。ふだんは畳んでおく。
class _DeveloperSection extends StatelessWidget {
  const _DeveloperSection();

  @override
  Widget build(BuildContext context) {
    return Theme(
      // ExpansionTile の上下の線を消す。
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        backgroundColor: Colors.white.withValues(alpha: 0.8),
        leading: const Icon(Icons.code, color: AppColors.textMuted),
        title: const Text(
          '開発者向け',
          style: TextStyle(fontSize: 14, color: AppColors.textMuted),
        ),
        children: [
          ListTile(
            leading: const Icon(Icons.tune),
            title: const Text('デバッグパネルを開く'),
            subtitle: const Text('位置・判定の生の値、デモの再生速度など'),
            onTap: () => _openDebugPanel(context),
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
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              'これらの値は lib/config/detection_config.dart で管理しています。',
              style: TextStyle(fontSize: 11.5, color: AppColors.textFaint),
            ),
          ),
        ],
      ),
    );
  }

  void _openDebugPanel(BuildContext context) {
    final controller = context.read<DetectionController>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      // シート内でも最新の値が流れるように購読しなおす。
      builder: (_) => ChangeNotifierProvider<DetectionController>.value(
        value: controller,
        child: Consumer<DetectionController>(
          builder: (_, c, _) => DebugPanel(controller: c),
        ),
      ),
    );
  }
}

/// プロフィール。名前は見本、レベルはポイントから出す。
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader();

  /// 1レベルに必要なポイント。
  static const _pointsPerLevel = 50;

  @override
  Widget build(BuildContext context) {
    final points = context.select<DetectionController, int>(
      (c) => c.pointStore.totalPoints,
    );
    final level = points ~/ _pointsPerLevel + 1;
    final next = level * _pointsPerLevel;
    final progress = (points % _pointsPerLevel) / _pointsPerLevel;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        children: [
          // 絵(avatar.png)には丸い枠まで描いてあるので、そのまま出す。
          // 無いときだけ、白い丸に人型アイコンを描く。
          AppIllustration(
            asset: AppImages.avatar,
            width: 92,
            height: 92,
            fallback: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.cardShadow,
                    blurRadius: 20,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(4),
              child: const CircleAvatar(
                backgroundColor: AppColors.mint,
                child: Icon(
                  Icons.person,
                  size: 48,
                  color: AppColors.brandButton,
                ),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'まなちゃり',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      TextSpan(
                        text: ' さん',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  style: TextStyle(color: AppColors.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  'Lv.$level',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.brandButton,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white,
                    valueColor: const AlwaysStoppedAnimation(AppColors.brand),
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '$points / $next pt',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 設定項目をまとめる白いカード。
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(children: children),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 22, 8, 8),
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: AppColors.textMuted,
      ),
    ),
  );
}

/// 街並みの絵が届くまでの代わり。四角いビルと塔を薄い緑で描く。
class _SkylinePainter extends CustomPainter {
  const _SkylinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.brand.withValues(alpha: 0.18);
    final far = Paint()..color = AppColors.brand.withValues(alpha: 0.10);
    final h = size.height;
    final w = size.width;

    // 奥のビル
    for (final (x, bw, bh) in const [
      (0.02, 0.08, 0.45),
      (0.12, 0.06, 0.62),
      (0.30, 0.09, 0.52),
      (0.52, 0.07, 0.70),
      (0.70, 0.10, 0.48),
      (0.88, 0.08, 0.58),
    ]) {
      canvas.drawRect(Rect.fromLTWH(x * w, h * (1 - bh), bw * w, h * bh), far);
    }
    // 手前のビル
    for (final (x, bw, bh) in const [
      (0.07, 0.07, 0.30),
      (0.20, 0.09, 0.40),
      (0.40, 0.08, 0.34),
      (0.60, 0.06, 0.42),
      (0.78, 0.09, 0.32),
      (0.92, 0.07, 0.38),
    ]) {
      canvas.drawRect(
        Rect.fromLTWH(x * w, h * (1 - bh), bw * w, h * bh),
        paint,
      );
    }
    // 塔(細い本体と先端)
    final towerX = w * 0.84;
    canvas.drawRect(Rect.fromLTWH(towerX - 3, h * 0.12, 6, h * 0.88), paint);
    canvas.drawPath(
      Path()
        ..moveTo(towerX - 9, h * 0.32)
        ..lineTo(towerX + 9, h * 0.32)
        ..lineTo(towerX, h * 0.02)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_SkylinePainter oldDelegate) => false;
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
