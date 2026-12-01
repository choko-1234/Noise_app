import 'dart:async';
import 'dart:collection';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../config/detection_config.dart';

/// 加速度センサーの揺れ具合を監視する。停止判定の補助に使う。
///
/// 重力を除去済みの [userAccelerometerEventStream] を使う。
/// 生の accelerometer は常時 9.8 の重力を含み、端末を傾けるだけで
/// 値が動くため、分散が「揺れ」ではなく「姿勢変化」を拾ってしまう。
class MotionMonitor {
  final Queue<_Sample> _buffer = Queue<_Sample>();
  StreamSubscription<UserAccelerometerEvent>? _subscription;

  /// センサーが使えない環境(macOS など)では null のままになる。
  bool _available = true;
  bool get isAvailable => _available;

  /// sensors_plus が実装を持つのは android / ios / web のみ。
  ///
  /// 非対応プラットフォーム(macOS など)で呼ぶと、プラグイン内部の
  /// `invokeMethod` が待たれないまま MissingPluginException を投げ、
  /// 補足できない非同期例外になる。呼ぶ前に弾く。
  static bool get _platformSupported {
    if (kIsWeb) return true;
    return Platform.isAndroid || Platform.isIOS;
  }

  void start() {
    if (_subscription != null) return;

    if (!_platformSupported) {
      _available = false;
      debugPrint(
        'このプラットフォームには加速度センサーがありません。'
        '停止判定はGPS速度のみで動作します。',
      );
      return;
    }

    try {
      _subscription =
          userAccelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval, // 約 20ms
          ).listen(
            (event) {
              final magnitude = math.sqrt(
                event.x * event.x + event.y * event.y + event.z * event.z,
              );
              _buffer.add(_Sample(DateTime.now(), magnitude));
              _trim();
            },
            onError: (Object error) {
              // デスクトップなど加速度センサーのない環境。
              // 補助判定は無効になるが、主判定(GPS速度)だけで動く。
              _available = false;
              _buffer.clear();
              debugPrint('加速度センサーを利用できません: $error');
            },
            cancelOnError: true,
          );
    } catch (error) {
      _available = false;
      debugPrint('加速度センサーの購読に失敗しました: $error');
    }
  }

  void _trim() {
    final cutoff = DateTime.now().subtract(DetectionConfig.accelWindow);
    while (_buffer.isNotEmpty && _buffer.first.at.isBefore(cutoff)) {
      _buffer.removeFirst();
    }
  }

  /// 直近 [DetectionConfig.accelWindow] の加速度ノルムの標本分散。
  /// サンプルが足りなければ null(利用側は判定を通過扱いにする)。
  double? get variance {
    _trim();
    if (_buffer.length < DetectionConfig.accelMinSamples) return null;

    final values = _buffer.map((s) => s.magnitude).toList(growable: false);
    final mean = values.reduce((a, b) => a + b) / values.length;

    var sumSq = 0.0;
    for (final v in values) {
      final d = v - mean;
      sumSq += d * d;
    }
    return sumSq / (values.length - 1);
  }

  /// 現在バッファに溜まっているサンプル数。デバッグ表示用。
  int get sampleCount => _buffer.length;

  /// 自前でバイブを鳴らした直後に呼ぶ。
  ///
  /// 端末を振動させると加速度の分散が跳ね上がり、
  /// [DetectionConfig.accelVarianceThreshold] を必ず超えて
  /// 「止まっていない」と誤判定される。自分で起こした揺れなので捨てる。
  /// サンプル数が [DetectionConfig.accelMinSamples] を割ると
  /// [variance] は null を返し、補助判定は通過扱いになる。
  void discardSamples() => _buffer.clear();

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    _buffer.clear();
  }
}

class _Sample {
  const _Sample(this.at, this.magnitude);
  final DateTime at;
  final double magnitude;
}
