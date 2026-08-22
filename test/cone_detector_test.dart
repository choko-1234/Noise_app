import 'package:flutter_test/flutter_test.dart';
import 'package:stop_manner/config/detection_config.dart';
import 'package:stop_manner/logic/cone_detector.dart';
import 'package:stop_manner/logic/geo.dart';
import 'package:stop_manner/models/stop_sign.dart';

/// 実データ(assets/stop_signs_nishiku.csv)にある実在の標識対。
/// 同じ南北の道路上に 17.4m 間隔で並び、方向ベクトルは互いに逆を向く。
///
/// northSign: dirBearing 0°   (上流は北 → 南向きに走るライダー用)
/// southSign: dirBearing 180° (上流は南 → 北向きに走るライダー用)
final northSign = StopSign(
  id: 1,
  lat: 33.5834007385606,
  lon: 130.401701563005,
  dirLat: 33.5834457046409,
  dirLon: 130.401701563005,
);

final southSign = StopSign(
  id: 2,
  lat: 33.5832446445531,
  lon: 130.401724901588,
  dirLat: 33.5831996784728,
  dirLon: 130.401724901588,
);

void main() {
  group('実データの前提', () {
    test('方向ベクトルの方位が想定どおり', () {
      expect(northSign.dirBearingDeg, closeTo(0.0, 0.5));
      expect(southSign.dirBearingDeg, closeTo(180.0, 0.5));
    });

    test('方向座標のオフセットは 5m 程度', () {
      final d = haversineMeters(
          southSign.lat, southSign.lon, southSign.dirLat, southSign.dirLon);
      expect(d, closeTo(5.0, 0.2));
    });

    test('2つの標識は 17m ほど離れている', () {
      final d =
          haversineMeters(northSign.lat, northSign.lon, southSign.lat, southSign.lon);
      expect(d, closeTo(17.4, 0.5));
    });
  });

  group('コーン判定 — 上流ベクトル方式(採用)', () {
    test('南側標識の南 10m はコーン内(北へ向かうライダー)', () {
      final p = offsetLatLng(southSign.lat, southSign.lon, 180.0, 10.0);
      final hit = findActiveCone(p.lat, p.lon, [southSign], upstreamVector: true);

      expect(hit, isNotNull);
      expect(hit!.sign.id, southSign.id);
      expect(hit.distanceMeters, closeTo(10.0, 0.5));
      expect(hit.angleErrorDeg, lessThan(1.0));
    });

    test('南側標識の北 10m はコーン外(通過後には反応しない)', () {
      final p = offsetLatLng(southSign.lat, southSign.lon, 0.0, 10.0);
      expect(findActiveCone(p.lat, p.lon, [southSign], upstreamVector: true), isNull);
    });

    // しきい値は実地調整で動かすので、値そのものではなく境界の前後で検証する。
    test('半頂角の境界: 内側は検知し、外側は検知しない', () {
      const half = DetectionConfig.coneHalfAngleDeg;
      final inside = offsetLatLng(southSign.lat, southSign.lon, 180.0 - (half - 5.0), 10.0);
      final outside = offsetLatLng(southSign.lat, southSign.lon, 180.0 - (half + 5.0), 10.0);

      expect(findActiveCone(inside.lat, inside.lon, [southSign], upstreamVector: true),
          isNotNull);
      expect(findActiveCone(outside.lat, outside.lon, [southSign], upstreamVector: true),
          isNull);
    });

    test('半径 15m の外には反応しない', () {
      final p = offsetLatLng(southSign.lat, southSign.lon, 180.0, 20.0);
      expect(findActiveCone(p.lat, p.lon, [southSign], upstreamVector: true), isNull);
    });

    test('対になった標識のうち、進行方向に合う方だけが選ばれる', () {
      // 南側標識の南 8m。北向きに走ってきたライダーの位置。
      final p = offsetLatLng(southSign.lat, southSign.lon, 180.0, 8.0);
      final hit = findActiveCone(
        p.lat,
        p.lon,
        [northSign, southSign],
        upstreamVector: true,
      );

      expect(hit, isNotNull);
      // 北側標識は 25m 先で半径外、かつ向きも合わない。
      expect(hit!.sign.id, southSign.id);
    });
  });

  group('コーン判定 — 当初仕様どおりの解釈は逆になる', () {
    test('南 10m / 北 10m の判定が入れ替わる', () {
      final south = offsetLatLng(southSign.lat, southSign.lon, 180.0, 10.0);
      final north = offsetLatLng(southSign.lat, southSign.lon, 0.0, 10.0);

      // これが仕様書どおりに実装した場合の挙動。実データでは 180° ずれるため、
      // 標識を通過したあとにしか反応しない。
      expect(findActiveCone(south.lat, south.lon, [southSign], upstreamVector: false),
          isNull);
      expect(findActiveCone(north.lat, north.lon, [southSign], upstreamVector: false),
          isNotNull);
    });
  });

  group('境界ケース', () {
    test('標識の真上では角度判定を省いて検知する', () {
      final hit = findActiveCone(southSign.lat, southSign.lon, [southSign]);
      expect(hit, isNotNull);
      expect(hit!.distanceMeters, lessThan(DetectionConfig.bearingUndefinedRadiusMeters));
    });

    test('候補が空なら null', () {
      expect(findActiveCone(southSign.lat, southSign.lon, const []), isNull);
    });
  });
}
