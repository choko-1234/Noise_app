import 'package:flutter/foundation.dart';

/// 下のタブのどれを開いているか。
///
/// チュートリアルが「借りるタブを開いたら次へ」と進めたり、
/// 「ホームに戻る」を案内したりするため、AppShell の外に出してある。
class AppTabController extends ChangeNotifier {
  static const home = 0;
  static const rental = 1;
  static const history = 2;
  static const settings = 3;

  int _index = home;
  int get index => _index;

  void select(int index) {
    if (_index == index) return;
    _index = index;
    notifyListeners();
  }
}
