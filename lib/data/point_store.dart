import '../models/stop_sign.dart';

/// ポイント獲得の1件。
class PointAward {
  const PointAward({
    required this.signId,
    required this.points,
    required this.at,
    required this.lat,
    required this.lon,
  });

  final int signId;
  final int points;
  final DateTime at;
  final double lat;
  final double lon;
}

/// ポイントを使った1件(レンタサイクルの割引など)。
class PointSpend {
  const PointSpend({
    required this.points,
    required this.reason,
    required this.at,
  });

  final int points;
  final String reason;
  final DateTime at;
}

/// ポイント残高と獲得履歴。プロトタイプなのでメモリ上のみで完結する。
class PointStore {
  final List<PointAward> _history = [];
  final List<PointSpend> _spends = [];

  /// 起動時に見せるダミー実績。デモで履歴画面が空にならないようにするため。
  int _seedPoints = 120;

  int get totalPoints =>
      _seedPoints +
      _history.fold<int>(0, (sum, a) => sum + a.points) -
      _spends.fold<int>(0, (sum, s) => sum + s.points);

  /// 新しい順の獲得履歴。
  List<PointAward> get history => List.unmodifiable(_history.reversed);

  /// このセッションで実際に検知した回数。
  int get sessionStopCount => _history.length;

  void add(PointAward award) => _history.add(award);

  /// 新しい順の使用履歴。
  List<PointSpend> get spends => List.unmodifiable(_spends.reversed);

  void spend(PointSpend spend) {
    if (spend.points <= 0) return;
    _spends.add(spend);
  }

  /// [since] 以降に獲得したポイントの合計。レンタル中の獲得分を出すのに使う。
  int pointsEarnedSince(DateTime since) => _history
      .where((a) => !a.at.isBefore(since))
      .fold<int>(0, (sum, a) => sum + a.points);

  /// 同じ標識で最後にポイントを得た時刻。まだなら null。
  DateTime? lastAwardAt(int signId) {
    for (var i = _history.length - 1; i >= 0; i--) {
      if (_history[i].signId == signId) return _history[i].at;
    }
    return null;
  }

  void reset() {
    _history.clear();
    _spends.clear();
    _seedPoints = 120;
  }
}

/// 履歴画面のモック用。実際に検知した分と混ぜて表示する。
class MockHistoryEntry {
  const MockHistoryEntry({
    required this.placeName,
    required this.points,
    required this.at,
  });

  final String placeName;
  final int points;
  final DateTime at;
}

/// 標識に付ける表示名。実データに交差点名が入っていないため、
/// IDから機械的に組み立てる。
String signDisplayName(StopSign sign) =>
    '福岡市西区の一時停止 #${sign.id.toString().padLeft(4, '0')}';
