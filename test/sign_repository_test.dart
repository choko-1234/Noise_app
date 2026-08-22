import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stop_manner/data/sign_repository.dart';
import 'package:stop_manner/logic/cone_detector.dart';
import 'package:stop_manner/logic/geo.dart';

void main() {
  group('CSV パース', () {
    test('ヘッダを飛ばして 4 列を読む', () {
      final repo = SignRepository.parseCsv(
        'latitude,longitude,direction_latitude,direction_longitude\n'
        '33.5832446445531,130.401724901588,33.5831996784728,130.401724901588\n'
        '33.5834007385606,130.401701563005,33.5834457046409,130.401701563005\n',
      );

      expect(repo.signs.length, 2);
      expect(repo.signs[0].dirBearingDeg, closeTo(180.0, 0.5));
      expect(repo.signs[1].dirBearingDeg, closeTo(0.0, 0.5));
    });

    test('空行と壊れた行は読み飛ばす', () {
      final repo = SignRepository.parseCsv(
        'latitude,longitude,direction_latitude,direction_longitude\n'
        '33.58,130.40,33.581,130.40\n'
        '\n'
        'broken,row\n'
        'not,a,number,here\n'
        '33.59,130.41,33.591,130.41\n',
      );
      expect(repo.signs.length, 2);
    });
  });

  group('実アセット', () {
    late SignRepository repo;

    setUpAll(() {
      // rootBundle を避け、ファイルから直接読む(単体テストのため)。
      repo = SignRepository.parseCsv(
          File('assets/stop_signs_nishiku.csv').readAsStringSync());
    });

    test('西区の全標識が読み込める', () {
      expect(repo.signs.length, 6926);
    });

    test('グリッド索引が候補を大幅に絞る', () {
      // 実在の標識の位置で検索する。
      final candidates = repo.near(33.5832446445531, 130.401724901588);
      expect(candidates, isNotEmpty);
      expect(candidates.length, lessThan(100)); // 6,926 件から十分絞れている
    });

    test('グリッドは半径 15m 内の標識を取りこぼさない', () {
      // 全件の総当たりと、グリッド経由の結果が一致することを確認する。
      var checked = 0;
      for (final sign in repo.signs.take(500)) {
        // 標識の上流 8m 地点 = コーンに入るはずの位置。
        final p = offsetLatLng(sign.lat, sign.lon, sign.dirBearingDeg, 8.0);

        final viaGrid = findActiveCone(p.lat, p.lon, repo.near(p.lat, p.lon));
        final viaScan = findActiveCone(p.lat, p.lon, repo.signs);

        expect(viaGrid?.sign.id, viaScan?.sign.id,
            reason: 'グリッドと総当たりの結果が一致しない (sign #${sign.id})');
        checked++;
      }
      expect(checked, 500);
    });

    test('デモ用シミュレーションルートが停止地点でコーンに入る', () {
      final lines = File('assets/sim_routes/demo_route.csv')
          .readAsLinesSync()
          .where((l) => l.trim().isNotEmpty)
          .skip(1)
          .toList();

      final states = <bool>[];
      for (final line in lines) {
        final parts = line.split(',');
        final lat = double.parse(parts[1]);
        final lon = double.parse(parts[2]);
        states.add(findActiveCone(lat, lon, repo.near(lat, lon)) != null);
      }

      // 走り始めはコーン外、停止中はコーン内。
      expect(states.first, isFalse);
      expect(states.sublist(13, 18).every((v) => v), isTrue,
          reason: '停止している 5 サンプルはすべてコーン内であるべき');
    });
  });
}
