/// Web 以外では何もしない。振動と音はアプリ版の仕組み(feedback_player.dart)で鳴らす。
class WebFeedback {
  Future<void> load(String assetKey) async {}
  void unlock() {}
  void playChime() {}
  void vibrate(List<int> pattern) {}
}
