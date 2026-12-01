import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stop_manner/data/sign_repository.dart';
import 'package:stop_manner/models/detection_state.dart';
import 'package:stop_manner/state/detection_controller.dart';

/// シミュレータを実時間で再生し、接近 → 停止 → 加点まで通ることを確認する。
///
/// 停止判定は実時計(3秒continue)を見ているため、再生を早送りすると成立しない。
/// そのため等倍で流す必要があり、テストに 25 秒ほどかかる。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('シミュレータ再生で 接近 → 停止 → ポイント付与 まで通る', () async {
    final repo = SignRepository.parseCsv(
        File('assets/stop_signs_nishiku.csv').readAsStringSync());
    final controller = DetectionController(repository: repo);
    addTearDown(controller.dispose);

    await controller.initialize();
    // 借りるまでは出発地点で待つので、借りたことにして走らせる。
    await controller.setRideActive(true);

    final seen = <DetectionUiState>{};
    final startPoints = controller.pointStore.totalPoints;

    // 1 サンプル/秒 × 28 サンプルのルート。停止成功は 16 秒あたり。
    for (var i = 0; i < 220; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      seen.add(controller.uiState);
      if (controller.pointStore.sessionStopCount > 0 &&
          seen.contains(DetectionUiState.stopping)) {
        break;
      }
    }

    expect(seen, contains(DetectionUiState.scanning),
        reason: '走り始めはコーン外なので scanning になるはず');
    expect(seen, contains(DetectionUiState.approaching),
        reason: 'コーンに入ったら approaching になるはず');
    expect(seen, contains(DetectionUiState.stopping),
        reason: '減速したら停止continueの計測に入るはず');

    expect(controller.pointStore.sessionStopCount, 1,
        reason: 'ポイントは1回だけ付与されるはず');
    expect(controller.pointStore.totalPoints, startPoints + 10);

    final award = controller.lastAward;
    expect(award, isNotNull);
    expect(award!.signId, isNotNull);

    // --- 二重付与されないこと ---
    // 停止したまま数秒待っても、同じ滞在中は加点されない。
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(controller.pointStore.sessionStopCount, 1,
        reason: '同じコーンに滞在している間は再付与されないはず');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
