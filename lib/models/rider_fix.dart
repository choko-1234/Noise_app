/// 位置の1サンプル。実GPSとシミュレータの両方がこの形で値を流す。
class RiderFix {
  const RiderFix({
    required this.lat,
    required this.lon,
    required this.speedMps,
    required this.accuracyMeters,
    required this.timestamp,
  });

  final double lat;
  final double lon;

  /// GPS が直接提供する速度 [m/s]。
  /// 位置の差分からは計算しない(都市部では位置がふらつくため)。
  /// iOS は速度が取れないとき **-1** を返すので、利用側で符号を確認すること。
  final double? speedMps;

  /// 水平精度 [m]。null は不明。
  final double? accuracyMeters;

  final DateTime timestamp;

  /// 速度が有効な値かどうか。
  bool get hasValidSpeed => speedMps != null && speedMps! >= 0;

  @override
  String toString() => 'RiderFix(${lat.toStringAsFixed(6)}, ${lon.toStringAsFixed(6)}, '
      'v=${speedMps?.toStringAsFixed(2)}, acc=${accuracyMeters?.toStringAsFixed(1)})';
}
