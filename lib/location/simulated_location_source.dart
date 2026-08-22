import 'dart:async';

import 'package:flutter/services.dart' show rootBundle;

import '../models/rider_fix.dart';
import 'location_source.dart';

/// 録画済みルートを再生する供給元。
///
/// 実機を自転車で走らせなくても、接近 → 減速 → 3秒停止 → 再発進の
/// 一連のフローを机上で再現できる。デモ会場での保険。
class SimulatedLocationSource implements LocationSource {
  SimulatedLocationSource({this.assetPath = 'assets/sim_routes/demo_route.csv'});

  final String assetPath;

  final _controller = StreamController<RiderFix>.broadcast();
  final List<_SimSample> _samples = [];

  Timer? _timer;
  int _index = 0;
  double _speedMultiplier = 1.0;
  bool _loaded = false;

  @override
  String get label => 'シミュレータ';

  @override
  Stream<RiderFix> get fixes => _controller.stream;

  /// 再生速度の倍率(×1 / ×2 / ×4)。
  double get speedMultiplier => _speedMultiplier;
  set speedMultiplier(double value) {
    _speedMultiplier = value;
    if (_timer != null) _scheduleNext();
  }

  /// 何サンプル目を再生中か。
  int get index => _index;
  int get sampleCount => _samples.length;
  bool get isPlaying => _timer != null;

  Future<void> _load() async {
    if (_loaded) return;
    final raw = await rootBundle.loadString(assetPath);

    for (final line in raw.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('elapsed_ms')) continue;

      final parts = trimmed.split(',');
      if (parts.length < 4) continue;

      _samples.add(_SimSample(
        elapsedMs: int.parse(parts[0]),
        lat: double.parse(parts[1]),
        lon: double.parse(parts[2]),
        speedMps: double.parse(parts[3]),
        accuracyMeters: parts.length > 4 ? double.tryParse(parts[4]) : null,
      ));
    }
    _loaded = true;
  }

  @override
  Future<void> start() async {
    await _load();
    if (_samples.isEmpty) return;
    if (_timer != null) return;
    _emitCurrentAndAdvance();
  }

  /// 最初から再生し直す。
  Future<void> restart() async {
    await stop();
    _index = 0;
    await start();
  }

  void _emitCurrentAndAdvance() {
    if (_index >= _samples.length) {
      // 末尾まで来たら先頭に戻す(デモ中に何度でも見せられるように)。
      _index = 0;
    }

    final sample = _samples[_index];
    _controller.add(RiderFix(
      lat: sample.lat,
      lon: sample.lon,
      speedMps: sample.speedMps,
      accuracyMeters: sample.accuracyMeters,
      timestamp: DateTime.now(),
    ));

    _index++;
    _scheduleNext();
  }

  void _scheduleNext() {
    _timer?.cancel();
    if (_samples.isEmpty) return;

    final current = _samples[(_index - 1).clamp(0, _samples.length - 1)];
    final next = _samples[_index % _samples.length];
    var deltaMs = next.elapsedMs - current.elapsedMs;
    if (deltaMs <= 0) deltaMs = 1000; // ループの折り返し

    final waitMs = (deltaMs / _speedMultiplier).round().clamp(16, 10000);
    _timer = Timer(Duration(milliseconds: waitMs), _emitCurrentAndAdvance);
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _controller.close();
  }
}

class _SimSample {
  const _SimSample({
    required this.elapsedMs,
    required this.lat,
    required this.lon,
    required this.speedMps,
    required this.accuracyMeters,
  });

  final int elapsedMs;
  final double lat;
  final double lon;
  final double speedMps;
  final double? accuracyMeters;
}
