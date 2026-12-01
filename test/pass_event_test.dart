import 'package:flutter_test/flutter_test.dart';
import 'package:stop_manner/data/sign_repository.dart';
import 'package:stop_manner/logic/geo.dart';
import 'package:stop_manner/models/rental.dart';
import 'package:stop_manner/models/rider_fix.dart';
import 'package:stop_manner/state/detection_controller.dart';

/// 標識を通り過ぎたときに「止まれた / 止まれなかった」が1件だけ流れること。
///
/// コーンの出口には3秒の猶予があり、実時計で判定している。
/// 1件あたり数秒かかる。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // stop_signs_demo.csv の1本目。方向座標は上流(ライダーが来る側)を指す。
  final repo = SignRepository.parseCsv(
    'latitude,longitude,direction_latitude,direction_longitude\n'
    '33.5740724000,130.2445906000,33.5740301598,130.2446092930\n',
  );
  final sign = repo.signs.first;

  late DetectionController controller;
  late List<PassEvent> events;

  setUp(() {
    controller = DetectionController(repository: repo);
    events = [];
    controller.passEvents.listen(events.add);
  });
  tearDown(() => controller.dispose());

  /// 標識から [bearing] の向きに [distance] m の地点を、速度 [speed] で通る。
  void at(double bearing, double distance, {double speed = 4.0}) {
    final p = offsetLatLng(sign.lat, sign.lon, bearing, distance);
    controller.debugFeedFix(RiderFix(
      lat: p.lat,
      lon: p.lon,
      speedMps: speed,
      accuracyMeters: 5,
      timestamp: DateTime.now(),
    ));
  }

  final upstream = sign.dirBearingDeg;
  final downstream = sign.travelBearingDeg;

  /// 標識を通り越して離れ、出口の猶予が切れるまで待つ。
  Future<void> leave() async {
    at(downstream, 40);
    await Future<void>.delayed(const Duration(milliseconds: 3300));
    at(downstream, 45);
  }

  test('近づいて止まらずに通り過ぎると、stopped:false が1件', () async {
    for (final d in [14.0, 12.0, 10.0, 8.0, 6.0]) {
      at(upstream, d);
    }
    await leave();
    await Future<void>.delayed(Duration.zero);

    expect(events, hasLength(1));
    expect(events.single.stopped, isFalse);
    expect(events.single.sign.id, sign.id);
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('近づいて3秒止まると、stopped:true が1件', () async {
    for (final d in [14.0, 12.0, 10.0, 8.0]) {
      at(upstream, d);
    }
    // 停止判定は実時計で3秒の継続を見る。
    for (var i = 0; i < 35; i++) {
      at(upstream, 6, speed: 0);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await leave();
    await Future<void>.delayed(Duration.zero);

    expect(events, hasLength(1));
    expect(events.single.stopped, isTrue);
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('逆走(標識から離れていく)は数えない', () async {
    for (final d in [2.0, 5.0, 8.0, 11.0, 14.0]) {
      at(upstream, d);
    }
    await leave();
    await Future<void>.delayed(Duration.zero);

    expect(events, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 20)));
}
