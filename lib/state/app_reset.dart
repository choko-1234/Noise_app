import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app_tab_controller.dart';
import 'detection_controller.dart';
import 'onboarding_controller.dart';
import 'rental_controller.dart';
import 'tutorial_controller.dart';

/// ログアウト。デモ発表で「初めて開いた様子」を何度でも見せるため、
/// ポイント・貸し出し・モード・チュートリアルをすべて初期化して起動画面に戻す。
Future<void> resetApp(BuildContext context) async {
  final tutorial = context.read<TutorialController?>();
  final rental = context.read<RentalController>();
  final detection = context.read<DetectionController>();
  final tabs = context.read<AppTabController>();
  final onboarding = context.read<OnboardingController>();

  // 先にチュートリアルを止める。貸し出しの取り消しで手順が進まないように。
  tutorial?.stop();
  rental.reset();
  await detection.resetForNewUser();
  tabs.select(AppTabController.home);

  // 最後に保存を消す。これで RootScreen が起動画面に切り替わる。
  await onboarding.clear();
}
