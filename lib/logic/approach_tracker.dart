import '../config/detection_config.dart';

/// コーン滞在中に「標識へ近づいてきたか」を追う。
///
/// コーンは位置の判定でしかないので、逆走してきたライダーも
/// 標識を通過したあとに同じ領域へ入ってしまう。
/// 正走なら標識までの距離は縮み、逆走なら伸びる。この差で区別する。
///
/// 1回の訪問につき1インスタンス。標識が変わったら [reset] すること。
class ApproachTracker {
  double? _maxDistance;
  bool _engaged = false;

  /// 標識へ十分近づいた形跡があるか。
  ///
  /// 一度 true になったら訪問中は下がらない。停止中の GPS の揺れで
  /// 距離がわずかに開いただけで「逆走」に転ぶのを防ぐ。
  bool get isEngaged => _engaged;

  /// この訪問で観測した最大距離。デバッグ表示用。
  double? get maxDistance => _maxDistance;

  /// 標識までの距離を1サンプル渡す。戻り値は [isEngaged]。
  bool update(double distanceMeters) {
    // 進入時の距離ではなく最大距離を基準にする。高速で近づいた場合、
    // コーン内の1発目の fix がすでに標識寄りのことがあり、
    // 進入時基準だと「近づいていない」と誤判定する。
    final max = _maxDistance =
        _maxDistance == null || distanceMeters > _maxDistance!
            ? distanceMeters
            : _maxDistance!;

    if (max - distanceMeters >= DetectionConfig.approachMarginMeters) {
      _engaged = true;
    }
    return _engaged;
  }

  void reset() {
    _maxDistance = null;
    _engaged = false;
  }
}
