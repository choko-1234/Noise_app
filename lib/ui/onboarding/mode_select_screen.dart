import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../state/detection_controller.dart';
import '../../state/onboarding_controller.dart';
import '../../state/tutorial_controller.dart';
import '../common/app_surfaces.dart';

/// 初回起動で最初に出す画面。シミュレータか実GPSかを選んでもらう。
class ModeSelectScreen extends StatefulWidget {
  const ModeSelectScreen({super.key});

  @override
  State<ModeSelectScreen> createState() => _ModeSelectScreenState();
}

class _ModeSelectScreenState extends State<ModeSelectScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: AppBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.cardShadow,
                        blurRadius: 24,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Image.asset(AppImages.stopSign, width: 64, height: 64),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'どちらで体験しますか？',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '「止まれ」の標識の前で3秒止まると、\nレンタサイクルの料金が安くなります。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.6,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 32),
              _ModeCard(
                icon: Icons.play_circle_outline,
                title: 'デモで体験する',
                badge: 'はじめての方におすすめ',
                description:
                    'デモの自転車が地図の上を自動で走ります。'
                    '家の中でも、座ったままでも試せます。',
                onTap: _busy
                    ? null
                    : () => _choose(LocationSourceKind.simulator),
              ),
              const SizedBox(height: 14),
              _ModeCard(
                icon: Icons.near_me_outlined,
                title: '実際に走って体験する',
                description:
                    'スマホの位置情報(GPS)を使います。'
                    '外で自転車に乗りながら試してください。',
                onTap: _busy ? null : _chooseGps,
              ),
              const SizedBox(height: 22),
              if (_busy)
                const Center(child: CircularProgressIndicator())
              else
                const Text(
                  'あとから設定でいつでも切り替えられます。',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.textFaint),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 実GPSは、位置情報の許可を求める前に理由を説明する。
  Future<void> _chooseGps() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '位置情報を使います',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            const _Bullet('近くの「止まれ」の標識に近づいたことを知るために使います。'),
            const _Bullet('アプリを開いている間だけ使います。'),
            const _Bullet('走っている間は画面をつけたままにしてください。'),
            const SizedBox(height: 8),
            const Text(
              'このあと「位置情報の利用を許可しますか？」と聞かれたら、'
              '「アプリの使用中は許可」を選んでください。',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('わかった'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) await _choose(LocationSourceKind.gps);
  }

  Future<void> _choose(LocationSourceKind kind) async {
    final detection = context.read<DetectionController>();
    final onboarding = context.read<OnboardingController>();
    final tutorial = context.read<TutorialController>();

    setState(() => _busy = true);
    await detection.setSource(kind);

    final error = detection.errorMessage;
    if (kind == LocationSourceKind.gps && error != null) {
      // 許可が得られなかった。デモに戻して、ここで選び直してもらう。
      await detection.setSource(LocationSourceKind.simulator);
      if (!mounted) return;
      setState(() => _busy = false);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('位置情報が使えませんでした'),
          content: Text('$error\n\nデモで体験することもできます。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    // モードを保存すると、起動画面がタブの画面に切り替わる。
    // この画面は起動画面の上に積んであるので、閉じて見えるようにする。
    if (!onboarding.tutorialDone) tutorial.start();
    await onboarding.saveMode(kind);
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.mint, Color(0xFFC6EBDB)],
              ),
            ),
            child: Icon(icon, color: AppColors.brandButton, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (badge != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandButton,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textFaint),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 3),
          child: Icon(Icons.check_circle, size: 17, color: AppColors.brand),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 14.5, height: 1.45),
          ),
        ),
      ],
    ),
  );
}
