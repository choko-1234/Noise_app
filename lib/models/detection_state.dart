/// ホーム画面が表示する検知の状態。
enum DetectionUiState {
  /// 位置情報の取得を待っている。
  waiting,

  /// 検知中。近くにコーンはない。
  scanning,

  /// コーン内にいるが、まだ止まっていない。
  approaching,

  /// コーン内で停止中。規定時間に達するのを待っている。
  stopping,

  /// 停止成功。演出を表示中。
  success,
}

extension DetectionUiStateLabel on DetectionUiState {
  String get label => switch (this) {
        DetectionUiState.waiting => '位置情報を取得中…',
        DetectionUiState.scanning => '標識を見守っています',
        DetectionUiState.approaching => '「止まれ」が近づいています',
        DetectionUiState.stopping => '止まっていることを確認中…',
        DetectionUiState.success => '一時停止できました！',
      };
}
