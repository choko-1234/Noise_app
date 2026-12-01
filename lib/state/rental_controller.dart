import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../config/rental_config.dart';
import '../data/point_store.dart';
import '../logic/geo.dart';
import '../models/rental.dart';
import 'detection_controller.dart';

/// レンタサイクルの貸し出しと返却(モック)。
///
/// 自転車本体とは連携できないので、借りる・返すはボタン操作だけで完結する。
/// 乗っている間は DetectionController の passEvents を記録し、
/// 返却時に RentalReceipt にまとめる。
class RentalController extends ChangeNotifier {
  RentalController(this._detection) {
    _passSubscription = _detection.passEvents.listen(_onPass);
  }

  final DetectionController _detection;
  late final StreamSubscription<PassEvent> _passSubscription;
  Timer? _clock;

  RentalPort? _from;
  RentalPort? get from => _from;

  DateTime? _startedAt;
  DateTime? get startedAt => _startedAt;

  bool get isRiding => _startedAt != null;

  final List<PassEvent> _passes = [];
  List<PassEvent> get passes => List.unmodifiable(_passes);

  int get stoppedCount => _passes.where((p) => p.stopped).length;

  Duration get elapsed =>
      _startedAt == null ? Duration.zero : DateTime.now().difference(_startedAt!);

  int get currentFareYen => RentalReceipt.fareFor(elapsed);

  int get earnedPoints {
    final start = _startedAt;
    return start == null ? 0 : _detection.pointStore.pointsEarnedSince(start);
  }

  /// 今返却したら何円引かれるか(上限つき)。
  int get discountPreviewYen => math.min(
        earnedPoints * RentalConfig.yenPerPoint,
        RentalReceipt.capFor(currentFareYen),
      );

  // ---- ポート(モック) ---------------------------------------------

  ({double lat, double lon})? _portAnchor;
  List<RentalPort> _ports = const [];

  /// 現在地から近い順のポートと距離。位置が取れていなければ空。
  ///
  /// ポートは最初に取れた現在地のまわりに置き、そのまま固定する。
  /// 毎回現在地から置き直すと、どこまで走っても「150m 先」になってしまう。
  List<({RentalPort port, double distance})> nearbyPorts() {
    final fix = _detection.lastFix;
    if (fix == null) return const [];

    final anchor = _portAnchor;
    if (anchor == null ||
        haversineMeters(anchor.lat, anchor.lon, fix.lat, fix.lon) >
            RentalConfig.mockPortReanchorMeters) {
      _placePorts(fix.lat, fix.lon);
    }

    final list = [
      for (final port in _ports)
        (port: port, distance: haversineMeters(fix.lat, fix.lon, port.lat, port.lon)),
    ]..sort((a, b) => a.distance.compareTo(b.distance));
    return list;
  }

  static const _portNames = ['駅前ポート', '公園入口ポート', '市役所通りポート'];
  /// 1つ目は進行方向(シミュレータは北向き)の真後ろに置く。
  /// 「ポートの目の前から走り出す」形にするため。
  static const _portBearings = [180.0, 90.0, 260.0];
  static const _portBikes = [8, 3, 12];

  void _placePorts(double lat, double lon) {
    _portAnchor = (lat: lat, lon: lon);
    _ports = [
      for (var i = 0; i < _portNames.length; i++)
        () {
          final p = offsetLatLng(lat, lon, _portBearings[i],
              RentalConfig.mockPortDistancesMeters[i]);
          return RentalPort(
            id: i,
            name: _portNames[i],
            lat: p.lat,
            lon: p.lon,
            bikesAvailable: _portBikes[i],
          );
        }(),
    ];
  }

  // ---- 貸し出し・返却 ---------------------------------------------

  void rent(RentalPort port) {
    if (isRiding) return;
    _from = port;
    _startedAt = DateTime.now();
    _passes.clear();
    // 経過時間と料金を1秒ごとに描き直す。
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
    _detection.setRideActive(true);
    notifyListeners();
  }

  /// 返却して精算する。割引に使ったポイントは残高から差し引く。
  RentalReceipt finish(RentalPort to) {
    final from = _from!;
    final start = _startedAt!;

    final receipt = RentalReceipt.compute(
      from: from,
      to: to,
      startedAt: start,
      endedAt: DateTime.now(),
      passes: _passes,
      earnedPoints: earnedPoints,
    );
    _detection.spendPoints(PointSpend(
      points: receipt.pointsUsed,
      reason: 'レンタサイクル割引',
      at: receipt.endedAt,
    ));

    _clock?.cancel();
    _clock = null;
    _from = null;
    _startedAt = null;
    _passes.clear();
    _detection.setRideActive(false);
    notifyListeners();
    return receipt;
  }

  /// 精算せずに最初の状態へ戻す(ログアウト用)。
  ///
  /// 乗っていれば取り消し、ポートの基準点も消して次の現在地に置き直させる。
  void reset() {
    _clock?.cancel();
    _clock = null;
    _from = null;
    _startedAt = null;
    _passes.clear();
    _portAnchor = null;
    _ports = const [];
    _detection.setRideActive(false);
    notifyListeners();
  }

  void _onPass(PassEvent event) {
    if (!isRiding) return;
    _passes.add(event);
    notifyListeners();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _passSubscription.cancel();
    super.dispose();
  }
}
