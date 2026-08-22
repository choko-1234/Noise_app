import 'dart:math' as math;

/// 地理計算のユーティリティ。すべて度数法で受け渡しする。
const double _earthRadiusMeters = 6371008.8; // WGS84 平均半径

double _rad(double deg) => deg * math.pi / 180.0;

double _deg(double rad) => rad * 180.0 / math.pi;

/// 2点間の大円距離 [m]。
double haversineMeters(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  final phi1 = _rad(lat1);
  final phi2 = _rad(lat2);
  final dPhi = _rad(lat2 - lat1);
  final dLambda = _rad(lon2 - lon1);

  final a = math.sin(dPhi / 2) * math.sin(dPhi / 2) +
      math.cos(phi1) * math.cos(phi2) * math.sin(dLambda / 2) * math.sin(dLambda / 2);
  return 2 * _earthRadiusMeters * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// 点1から点2への方位角 [0, 360)。真北が 0、東が 90。
double bearingDeg(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  final phi1 = _rad(lat1);
  final phi2 = _rad(lat2);
  final dLambda = _rad(lon2 - lon1);

  final y = math.sin(dLambda) * math.cos(phi2);
  final x = math.cos(phi1) * math.sin(phi2) -
      math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
  return (_deg(math.atan2(y, x)) + 360.0) % 360.0;
}

/// 2つの方位角の差を [0, 180] に正規化して返す。
double angleDiffDeg(double a, double b) {
  final d = ((a - b) % 360.0 + 360.0) % 360.0;
  return d > 180.0 ? 360.0 - d : d;
}

/// 起点から指定方位・距離だけ進んだ点を返す。コーンの可視化とテストで使う。
({double lat, double lon}) offsetLatLng(
  double lat,
  double lon,
  double bearing,
  double distanceMeters,
) {
  final delta = distanceMeters / _earthRadiusMeters;
  final theta = _rad(bearing);
  final phi1 = _rad(lat);
  final lambda1 = _rad(lon);

  final sinPhi2 = math.sin(phi1) * math.cos(delta) +
      math.cos(phi1) * math.sin(delta) * math.cos(theta);
  final phi2 = math.asin(sinPhi2);
  final lambda2 = lambda1 +
      math.atan2(
        math.sin(theta) * math.sin(delta) * math.cos(phi1),
        math.cos(delta) - math.sin(phi1) * sinPhi2,
      );

  return (lat: _deg(phi2), lon: (_deg(lambda2) + 540.0) % 360.0 - 180.0);
}
