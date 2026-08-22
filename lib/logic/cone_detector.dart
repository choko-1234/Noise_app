import '../config/detection_config.dart';
import '../models/stop_sign.dart';
import 'geo.dart';

/// コーン判定の結果1件。
class ConeHit {
  const ConeHit({
    required this.sign,
    required this.distanceMeters,
    required this.angleErrorDeg,
  });

  final StopSign sign;
  final double distanceMeters;

  /// 方向ベクトルからのずれ [0, 180]。小さいほど正面から近づいている。
  final double angleErrorDeg;
}

/// 与えられた候補の中から、ユーザーが今いるコーンを1件返す。該当なしなら null。
///
/// [upstreamVector] は解釈の切替。省略時は [DetectionConfig.coneUsesUpstreamVector]。
/// デバッグパネルで両解釈を並べるために引数で上書きできるようにしてある。
ConeHit? findActiveCone(
  double lat,
  double lon,
  Iterable<StopSign> candidates, {
  bool? upstreamVector,
  double radiusMeters = DetectionConfig.coneRadiusMeters,
  double halfAngleDeg = DetectionConfig.coneHalfAngleDeg,
}) {
  final useUpstream = upstreamVector ?? DetectionConfig.coneUsesUpstreamVector;
  ConeHit? best;

  for (final sign in candidates) {
    final distance = haversineMeters(lat, lon, sign.lat, sign.lon);
    if (distance > radiusMeters) continue;

    // 標識の真上付近では方位が不定になるので角度判定を省く。
    var angleError = 0.0;
    if (distance >= DetectionConfig.bearingUndefinedRadiusMeters) {
      final observed = useUpstream
          ? bearingDeg(sign.lat, sign.lon, lat, lon) // 標識 → ユーザー(採用)
          : bearingDeg(lat, lon, sign.lat, sign.lon); // ユーザー → 標識(当初仕様)
      angleError = angleDiffDeg(observed, sign.dirBearingDeg);
      if (angleError > halfAngleDeg) continue;
    }

    // 標識は 17m 前後の間隔で対になって並ぶため、複数該当したら最近傍を採る。
    if (best == null || distance < best.distanceMeters) {
      best = ConeHit(
        sign: sign,
        distanceMeters: distance,
        angleErrorDeg: angleError,
      );
    }
  }

  return best;
}
