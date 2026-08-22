import '../logic/geo.dart';

/// 一時停止標識1件。
///
/// CSV の 4 列は元データ(福岡県警の交通規制情報)の
///   - `規制場所の経度緯度`   → lat / lon
///   - `進入方向(座標)`      → dirLat / dirLon
/// に対応する。方向座標は標識からきっかり 5.006m 離れた
/// 「向きを表すだけの点」で、**上流(ライダーが来る側)** を指す。
class StopSign {
  StopSign({
    required this.id,
    required this.lat,
    required this.lon,
    required this.dirLat,
    required this.dirLon,
  }) : dirBearingDeg = bearingDeg(lat, lon, dirLat, dirLon);

  final int id;
  final double lat;
  final double lon;
  final double dirLat;
  final double dirLon;

  /// bearing(標識 → 方向座標)。毎tickの atan2 を避けるため読込時に前計算する。
  final double dirBearingDeg;

  /// ライダーが進むべき向き(上流の逆)。表示とデバッグ用。
  double get travelBearingDeg => (dirBearingDeg + 180.0) % 360.0;

  @override
  String toString() => 'StopSign(#$id, $lat, $lon, dir=${dirBearingDeg.toStringAsFixed(0)}°)';
}
