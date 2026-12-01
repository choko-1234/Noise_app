import 'package:flutter/widgets.dart';

/// チュートリアルでスポットライトを当てる場所の目印。
///
/// 対象のウィジェットにこのキーを付けておくと、オーバーレイが
/// 画面上の位置と大きさを読み取って、そこだけを明るく切り抜く。
/// 同じキーを同時に2か所で使わないこと。
abstract final class TutorialTargets {
  static final homeTab = GlobalKey(debugLabel: 'tutorial.homeTab');
  static final rentTab = GlobalKey(debugLabel: 'tutorial.rentTab');
  static final firstPort = GlobalKey(debugLabel: 'tutorial.firstPort');
  static final unlockButton = GlobalKey(debugLabel: 'tutorial.unlockButton');
  static final statusCard = GlobalKey(debugLabel: 'tutorial.statusCard');
  static final returnButton = GlobalKey(debugLabel: 'tutorial.returnButton');
  static final firstReturnPort = GlobalKey(debugLabel: 'tutorial.firstReturnPort');
  static final summaryCard = GlobalKey(debugLabel: 'tutorial.summaryCard');
}
