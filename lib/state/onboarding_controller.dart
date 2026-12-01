import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'detection_controller.dart';

/// 初回起動の状態(選んだモードと、チュートリアルを終えたか)を端末に保存する。
class OnboardingController extends ChangeNotifier {
  OnboardingController(this._prefs);

  final SharedPreferences _prefs;

  static const _modeKey = 'onboarding.mode';
  static const _tutorialDoneKey = 'onboarding.tutorialDone';

  /// 端末から読み込む。runApp の前に1回だけ呼ぶ。
  static Future<OnboardingController> load() async =>
      OnboardingController(await SharedPreferences.getInstance());

  /// 最初の画面でモードを選んだか。選ぶまではモード選択画面を出す。
  bool get hasChosenMode => _prefs.getString(_modeKey) != null;

  /// 選んだモード。まだ選んでいなければシミュレータ扱い。
  LocationSourceKind get mode => _prefs.getString(_modeKey) == 'gps'
      ? LocationSourceKind.gps
      : LocationSourceKind.simulator;

  bool get tutorialDone => _prefs.getBool(_tutorialDoneKey) ?? false;

  Future<void> saveMode(LocationSourceKind kind) async {
    await _prefs.setString(
        _modeKey, kind == LocationSourceKind.gps ? 'gps' : 'simulator');
    notifyListeners();
  }

  /// 保存した内容をすべて消す(ログアウト用)。起動画面からやり直しになる。
  Future<void> clear() async {
    await _prefs.remove(_modeKey);
    await _prefs.remove(_tutorialDoneKey);
    notifyListeners();
  }

  Future<void> setTutorialDone(bool done) async {
    await _prefs.setBool(_tutorialDoneKey, done);
    notifyListeners();
  }
}
