import 'package:flutter_test/flutter_test.dart';
import 'package:stop_manner/config/detection_config.dart';
import 'package:stop_manner/logic/cone_detector.dart';
import 'package:stop_manner/logic/cone_tracker.dart';
import 'package:stop_manner/logic/geo.dart';
import 'package:stop_manner/models/stop_sign.dart';

/// 上流が南を向いた標識。北へ走るライダー用。
final southSign = StopSign(
  id: 2,
  lat: 33.5832446445531,
  lon: 130.401724901588,
  dirLat: 33.5831996784728,
  dirLon: 130.401724901588,
);

/// 標識の真南 [meters] の地点。
({double lat, double lon}) southOf(double meters) =>
    offsetLatLng(southSign.lat, southSign.lon, 180.0, meters);

void main() {
  late ConeTracker tracker;
  late DateTime now;

  setUp(() {
    tracker = ConeTracker();
    now = DateTime(2026, 1, 1, 12);
  });

  ConeHit? update(double metersSouth, {Duration after = Duration.zero}) {
    now = now.add(after);
    final p = southOf(metersSouth);
    return tracker.update(p.lat, p.lon, [southSign], now);
  }

  group('進入', () {
    test('進入は厳しいしきい値のまま。15m の外からは入れない', () {
      expect(update(17.0), isNull);
      expect(update(20.0), isNull);
    });

    test('15m 以内に入れば保持する', () {
      expect(update(10.0), isNotNull);
      expect(tracker.held, isNotNull);
    });
  });

  group('ヒステリシス — 境界のガタつきを吸収する', () {
    test('一度入れば、進入半径を少し超えても中のまま', () {
      expect(update(14.0), isNotNull);

      // 静止していても GPS は数m揺れる。15m を跨いでも落とさない。
      expect(update(15.6, after: const Duration(milliseconds: 500)), isNotNull);
      expect(update(13.9, after: const Duration(milliseconds: 500)), isNotNull);
      expect(update(16.1, after: const Duration(milliseconds: 500)), isNotNull);
      expect(update(14.5, after: const Duration(milliseconds: 500)), isNotNull);
    });

    test('退出半径を超えたら、猶予のあとに外れる', () {
      expect(update(10.0), isNotNull);

      // 退出半径(20m)より外。猶予の間はまだ中。
      final justOutside = DetectionConfig.coneExitRadiusMeters + 5.0;
      expect(update(justOutside, after: const Duration(seconds: 1)), isNotNull,
          reason: '猶予時間内なので保持される');

      // 猶予の判定は <= なので、境界ちょうどではまだ中。超えさせる。
      expect(
        update(justOutside,
            after: DetectionConfig.coneExitGrace + const Duration(seconds: 1)),
        isNull,
        reason: '猶予を超えたら外れる',
      );
    });

    test('猶予の消化中に戻ってくれば、猶予はリセットされる', () {
      expect(update(10.0), isNotNull);
      expect(update(40.0, after: const Duration(seconds: 2)), isNotNull);

      // 一発の外れ値のあと復帰。
      expect(update(10.0, after: const Duration(milliseconds: 500)), isNotNull);
      expect(tracker.isCoasting, isFalse);

      // ここからまた猶予が始まるので、2秒ではまだ外れない。
      expect(update(40.0, after: const Duration(seconds: 2)), isNotNull);
    });
  });

  group('逆走側', () {
    test('標識の北側(下流)はコーンに入らない', () {
      final p = offsetLatLng(southSign.lat, southSign.lon, 0.0, 10.0);
      expect(tracker.update(p.lat, p.lon, [southSign], now), isNull);
    });
  });
}
