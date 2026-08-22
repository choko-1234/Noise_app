import 'package:flutter_test/flutter_test.dart';
import 'package:stop_manner/logic/stop_judge.dart';

void main() {
  final t0 = DateTime(2026, 8, 9, 12, 0, 0);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  group('停止判定', () {
    test('3秒continueしてはじめて成功する', () {
      final judge = StopJudge();

      expect(judge.update(speedMps: 0.1, accelVariance: 0.02, now: at(0)),
          StopPhase.holding);
      expect(judge.update(speedMps: 0.1, accelVariance: 0.02, now: at(2999)),
          StopPhase.holding);
      expect(judge.update(speedMps: 0.1, accelVariance: 0.02, now: at(3000)),
          StopPhase.succeeded);
    });

    test('途中で動き出すとタイマーがリセットされる', () {
      final judge = StopJudge();

      judge.update(speedMps: 0.1, accelVariance: 0.02, now: at(0));
      judge.update(speedMps: 0.1, accelVariance: 0.02, now: at(2000));
      // 2秒目で加速 → リセット
      expect(judge.update(speedMps: 3.0, accelVariance: 1.5, now: at(2500)),
          StopPhase.notStopped);
      // 再び停止。ここから改めて 3 秒必要。
      judge.update(speedMps: 0.1, accelVariance: 0.02, now: at(3000));
      expect(judge.update(speedMps: 0.1, accelVariance: 0.02, now: at(5500)),
          StopPhase.holding);
      expect(judge.update(speedMps: 0.1, accelVariance: 0.02, now: at(6000)),
          StopPhase.succeeded);
    });

    test('★ iOS の speed = -1(無効値)を停止扱いしない', () {
      final judge = StopJudge();

      // -1 は「速度不明」であって「止まっている」ではない。
      // これを通すと走行中に加点され続ける。
      for (final ms in [0, 1000, 2000, 3000, 4000, 5000]) {
        expect(judge.update(speedMps: -1.0, accelVariance: 0.02, now: at(ms)),
            StopPhase.notStopped);
      }
    });

    test('速度が null のときも停止扱いしない', () {
      final judge = StopJudge();
      expect(judge.update(speedMps: null, accelVariance: 0.02, now: at(0)),
          StopPhase.notStopped);
      expect(judge.update(speedMps: null, accelVariance: 0.02, now: at(4000)),
          StopPhase.notStopped);
    });

    test('しきい値を超える速度では成立しない', () {
      final judge = StopJudge();
      expect(judge.update(speedMps: 0.6, accelVariance: 0.02, now: at(0)),
          StopPhase.notStopped);
      expect(judge.update(speedMps: 0.6, accelVariance: 0.02, now: at(4000)),
          StopPhase.notStopped);
    });

    test('速度が停止でも、加速度の揺れが大きければ成立しない', () {
      final judge = StopJudge();
      // GPS が 0 に張り付いていても、実際には揺れている(押し歩き等)ケース。
      expect(judge.update(speedMps: 0.0, accelVariance: 2.0, now: at(0)),
          StopPhase.notStopped);
      expect(judge.update(speedMps: 0.0, accelVariance: 2.0, now: at(4000)),
          StopPhase.notStopped);
    });

    test('加速度が null(サンプル不足)でも主判定を妨げない', () {
      final judge = StopJudge();
      judge.update(speedMps: 0.0, accelVariance: null, now: at(0));
      expect(judge.update(speedMps: 0.0, accelVariance: null, now: at(3000)),
          StopPhase.succeeded);
    });

    test('reset で最初からやり直しになる', () {
      final judge = StopJudge();
      judge.update(speedMps: 0.0, accelVariance: 0.02, now: at(0));
      judge.reset();
      expect(judge.phase, StopPhase.notStopped);
      expect(judge.progressAt(at(0)), 0.0);

      judge.update(speedMps: 0.0, accelVariance: 0.02, now: at(2000));
      expect(judge.update(speedMps: 0.0, accelVariance: 0.02, now: at(4000)),
          StopPhase.holding);
    });

    test('進捗と残り時間', () {
      final judge = StopJudge();
      judge.update(speedMps: 0.0, accelVariance: 0.02, now: at(0));

      expect(judge.progressAt(at(1500)), closeTo(0.5, 0.01));
      expect(judge.remainingAt(at(1500)).inMilliseconds, 1500);
      expect(judge.progressAt(at(9000)), 1.0);
      expect(judge.remainingAt(at(9000)), Duration.zero);
    });
  });
}
