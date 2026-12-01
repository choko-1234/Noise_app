import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'config/app_colors.dart';
import 'config/app_theme.dart';
import 'state/app_tab_controller.dart';
import 'state/detection_controller.dart';
import 'state/onboarding_controller.dart';
import 'state/rental_controller.dart';
import 'state/tutorial_controller.dart';
import 'ui/home_screen.dart';
import 'ui/mock/history_screen.dart';
import 'ui/mock/settings_screen.dart';
import 'ui/onboarding/tutorial_overlay.dart';
import 'ui/onboarding/tutorial_targets.dart';
import 'ui/onboarding/welcome_screen.dart';
import 'ui/rental/rental_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 選んだモードで位置の供給元を作るため、画面より先に読み込む。
  final onboarding = await OnboardingController.load();
  runApp(StopMannerApp(onboarding: onboarding));
}

class StopMannerApp extends StatelessWidget {
  const StopMannerApp({super.key, required this.onboarding});

  final OnboardingController onboarding;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<OnboardingController>.value(value: onboarding),
        ChangeNotifierProvider<AppTabController>(
          create: (_) => AppTabController(),
        ),
        ChangeNotifierProvider<DetectionController>(
          create: (_) =>
              DetectionController(initialSource: onboarding.mode)..initialize(),
        ),
        ChangeNotifierProvider<RentalController>(
          create: (context) =>
              RentalController(context.read<DetectionController>()),
        ),
        ChangeNotifierProvider<TutorialController>(
          create: (context) {
            final tutorial = TutorialController(
              context.read<DetectionController>(),
              context.read<RentalController>(),
              context.read<AppTabController>(),
              onboarding,
            );
            // モードは選んだが、チュートリアルの途中でアプリを閉じた人には続きから。
            if (onboarding.hasChosenMode && !onboarding.tutorialDone) {
              tutorial.start();
            }
            return tutorial;
          },
        ),
      ],
      child: MaterialApp(
        title: 'まなちゃり',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        // シートや画面遷移の上にもスポットライトを重ねるため、Navigator ごと包む。
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          // どの画面も淡い地なので、時刻や電池の表示は濃い色にする。
          value: SystemUiOverlayStyle.dark,
          // ブラウザは画面に触れるまで音を鳴らさないので、タップのたびに許可を取る。
          // Listener はタップの処理中に呼ばれるので、ブラウザがそれを操作として認める。
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerUp: (_) =>
                context.read<DetectionController>().unlockFeedback(),
            child: TutorialOverlay(child: child!),
          ),
        ),
        home: const RootScreen(),
      ),
    );
  }
}

/// 読み込み中 → 起動画面(初回とログアウト後) → タブの画面、の振り分け。
class RootScreen extends StatelessWidget {
  const RootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ready = context.select<DetectionController, bool>((c) => c.isReady);
    final chosen = context.select<OnboardingController, bool>(
      (c) => c.hasChosenMode,
    );

    if (!ready) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('標識データを読み込んでいます…'),
            ],
          ),
        ),
      );
    }
    return chosen ? const AppShell() : const WelcomeScreen();
  }
}

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _screens = [
    HomeScreen(),
    RentalScreen(),
    HistoryScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final tabs = context.watch<AppTabController>();

    return Scaffold(
      body: IndexedStack(index: tabs.index, children: _screens),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: AppColors.cardShadow,
              blurRadius: 20,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: tabs.index,
          onDestinationSelected: tabs.select,
          destinations: [
            NavigationDestination(
              key: TutorialTargets.homeTab,
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: 'ホーム',
            ),
            NavigationDestination(
              key: TutorialTargets.rentTab,
              icon: const Icon(Icons.pedal_bike_outlined),
              selectedIcon: const Icon(Icons.pedal_bike),
              label: '借りる',
            ),
            const NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history),
              label: '履歴',
            ),
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: '設定',
            ),
          ],
        ),
      ),
    );
  }
}
