import '../config/detection_config.dart';
import '../models/stop_sign.dart';
import 'cone_detector.dart';

/// コーンの出入りを、GPS のブレに耐える形で追跡する。
///
/// [findActiveCone] は 1サンプルだけを見る純粋な判定なので、
/// 境界付近では結果がガタつく。そのまま使うと停止判定がリセットされ続ける。
/// ここで「入るのは厳しく、出るのは緩く」を担当する。
class ConeTracker {
  ConeHit? _held;
  DateTime? _outsideSince;

  /// いま保持しているコーン。判定に使うのはこの値。
  ConeHit? get held => _held;

  /// 緩いしきい値からも外れて、猶予時間の消化を待っている状態か。
  /// デバッグ表示用。
  bool get isCoasting => _outsideSince != null;

  ConeHit? update(
    double lat,
    double lon,
    Iterable<StopSign> candidates,
    DateTime now,
  ) {
    // 1) 通常のしきい値で入れるなら、それが正。
    final entered = findActiveCone(lat, lon, candidates);
    if (entered != null) {
      _held = entered;
      _outsideSince = null;
      return entered;
    }

    final held = _held;
    if (held == null) return null;

    // 2) 保持中の標識だけ、緩いしきい値で「まだ中」か見る。
    //    他の標識に緩い判定を適用すると、隣の標識を巻き込んでしまう。
    final staying = findActiveCone(
      lat,
      lon,
      [held.sign],
      radiusMeters: DetectionConfig.coneExitRadiusMeters,
      halfAngleDeg: DetectionConfig.coneExitHalfAngleDeg,
    );
    if (staying != null) {
      _held = staying;
      _outsideSince = null;
      return staying;
    }

    // 3) 緩い判定からも外れた。猶予の間は直前の値を維持する。
    //    ここで即座に null を返すと、一発の外れ値で停止判定が飛ぶ。
    _outsideSince ??= now;
    if (now.difference(_outsideSince!) <= DetectionConfig.coneExitGrace) {
      return held;
    }

    _held = null;
    _outsideSince = null;
    return null;
  }

  void reset() {
    _held = null;
    _outsideSince = null;
  }
}
