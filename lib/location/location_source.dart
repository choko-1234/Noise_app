import '../models/rider_fix.dart';

/// 位置の供給元。実GPSとシミュレータを差し替えられるようにするための抽象。
abstract class LocationSource {
  /// 画面に出す供給元の名前。
  String get label;

  /// 位置サンプルのストリーム。
  Stream<RiderFix> get fixes;

  /// 供給を開始する。権限の要求などもここで行う。
  Future<void> start();

  /// 供給を停止する。
  Future<void> stop();

  /// 後始末。
  Future<void> dispose();
}
