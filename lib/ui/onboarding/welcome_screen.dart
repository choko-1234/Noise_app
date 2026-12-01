import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../common/app_surfaces.dart';
import 'mode_select_screen.dart';

/// 最初に開いたときの画面。「はじめる」でモード選択へ進む。
///
/// 絵(welcome_hero.png)にはロゴとキャッチコピーが描き込まれているので、
/// 絵があるときはボタンだけを重ねる。絵が無いときは代わりにロゴと文字を描く。
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AppBackground(child: SizedBox.expand()),
          const AppIllustration(
            asset: AppImages.welcomeHero,
            // 上端(ロゴ)を基準に合わせ、画面の縦横比が違っても題字が切れないようにする。
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            fallback: _HeroFallback(),
          ),
          // 下のボタンが絵の上でも読めるよう、下端を白くぼかす。
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 220,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00F8FCFA), Color(0xCCF8FCFA)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 12),
              child: Column(
                children: [
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const ModeSelectScreen()),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      elevation: 6,
                      shadowColor: AppColors.brand.withValues(alpha: 0.4),
                    ),
                    child: const Row(
                      children: [
                        SizedBox(width: 24),
                        Expanded(
                          child: Text('はじめる',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 17)),
                        ),
                        Icon(Icons.chevron_right, size: 24),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('デモ版ではログインは不要です。「はじめる」から進んでください'),
                      ),
                    ),
                    style: TextButton.styleFrom(foregroundColor: AppColors.ink),
                    child: const Text('ログイン'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 起動画面の絵が無いときの代わり。ロゴ・キャッチコピーと、大きな自転車の丸。
class _HeroFallback extends StatelessWidget {
  const _HeroFallback();

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 48),
          child: Column(
            children: [
              const Icon(Icons.pedal_bike, size: 64, color: AppColors.brand),
              const SizedBox(height: 4),
              const Text(
                'まなちゃり',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  color: Color(0xFF145A46),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '自転車マナーに価値を。',
                style: TextStyle(
                  fontSize: 15,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFE6F2FB), AppColors.mint],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.brand.withValues(alpha: 0.15),
                      blurRadius: 40,
                      spreadRadius: 6,
                    ),
                  ],
                ),
                child: const Icon(Icons.directions_bike,
                    size: 120, color: AppColors.brand),
              ),
              const Spacer(flex: 2),
            ],
          ),
        ),
      );
}
