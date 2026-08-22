import '../config/detection_config.dart';

enum StopPhase {
  /// 止まっていない。
  notStopped,

  /// 止まっているが、まだ規定時間に達していない。
  holding,

  /// 停止成功。
  succeeded,
}

/// コーン内にいる間の「一時停止した」判定。
///
/// 主判定は GPS が直接提供する速度、補助判定は加速度の分散。
/// 両方を満たす状態が [DetectionConfig.stopHoldDuration] continueしたら成功。
class StopJudge {
  DateTime? _holdStart;
  StopPhase _phase = StopPhase.notStopped;

  StopPhase get phase => _phase;

  /// 停止continue時間の進捗 [0.0, 1.0]。プログレス表示に使う。
  double progressAt(DateTime now) {
    final start = _holdStart;
    if (start == null) return 0.0;
    final elapsed = now.difference(start).inMilliseconds;
    final total = DetectionConfig.stopHoldDuration.inMilliseconds;
    if (total <= 0) return 1.0;
    return (elapsed / total).clamp(0.0, 1.0);
  }

  /// 停止continue時間の残り。
  Duration remainingAt(DateTime now) {
    final start = _holdStart;
    if (start == null) return DetectionConfig.stopHoldDuration;
    final left = DetectionConfig.stopHoldDuration - now.difference(start);
    return left.isNegative ? Duration.zero : left;
  }

  /// 1サンプル分の更新。
  ///
  /// [speedMps] は GPS が返す速度そのまま。位置の差分から計算した値を渡さないこと。
  /// [accelVariance] はサンプル不足なら null を渡す。
  StopPhase update({
    required double? speedMps,
    required double? accelVariance,
    required DateTime now,
  }) {
    // ★ iOS の CLLocation.speed は速度が取れないとき -1 を返す。
    //   `speedMps >= 0` を必ず課さないと、走行中に「停止成功」と誤判定する。
    final speedOk = speedMps != null &&
        speedMps >= 0 &&
        speedMps <= DetectionConfig.stopSpeedThresholdMps;

    // 補助判定。サンプルが溜まっていないうちは主判定を妨げない。
    final motionOk = accelVariance == null ||
        accelVariance <= DetectionConfig.accelVarianceThreshold;

    if (speedOk && motionOk) {
      _holdStart ??= now;
      _phase = now.difference(_holdStart!) >= DetectionConfig.stopHoldDuration
          ? StopPhase.succeeded
          : StopPhase.holding;
    } else {
      _holdStart = null;
      _phase = StopPhase.notStopped;
    }
    return _phase;
  }

  /// コーンを出た / 別の標識に移ったときに呼ぶ。
  void reset() {
    _holdStart = null;
    _phase = StopPhase.notStopped;
  }
}
