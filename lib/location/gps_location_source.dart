import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';

import '../config/detection_config.dart';
import '../models/rider_fix.dart';
import 'location_source.dart';

/// 位置情報の権限を確認し、必要なら要求する。
/// 使えない場合は理由つきのエラーを投げる。
Future<void> ensureLocationPermission() async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    throw StateError('位置情報サービスが無効です。端末の設定から有効にしてください。');
  }

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      throw StateError('位置情報の利用が許可されませんでした。');
    }
  }

  if (permission == LocationPermission.deniedForever) {
    throw StateError('位置情報の利用が恒久的に拒否されています。アプリの設定から許可してください。');
  }
}

/// 実機の GPS から位置を取る供給元。
class GpsLocationSource implements LocationSource {
  final _controller = StreamController<RiderFix>.broadcast();
  StreamSubscription<Position>? _subscription;

  @override
  String get label => 'GPS';

  @override
  Stream<RiderFix> get fixes => _controller.stream;

  @override
  Future<void> start() async {
    if (_subscription != null) return;
    await ensureLocationPermission();

    _subscription =
        Geolocator.getPositionStream(locationSettings: _settings()).listen(
      (position) {
        _controller.add(RiderFix(
          lat: position.latitude,
          lon: position.longitude,
          // GPS が返す速度をそのまま渡す。加工しない。
          speedMps: position.speed,
          accuracyMeters: position.accuracy,
          timestamp: position.timestamp,
        ));
      },
      onError: _controller.addError,
    );
  }

  LocationSettings _settings() {
    // ★ distanceFilter は必ず 0。
    //   0 以外だと停止中に位置更新が届かず、3秒continueの判定が成立しない。
    const accuracy = LocationAccuracy.bestForNavigation;
    const distanceFilter = DetectionConfig.gpsDistanceFilterMeters;

    if (kIsWeb) {
      return const LocationSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
      );
    }

    if (Platform.isIOS || Platform.isMacOS) {
      return AppleSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
        // ★ iOS は静止を検知すると位置更新を自動で止めてしまう。
        //   止められると停止時間を測れないので必ず false。
        pauseLocationUpdatesAutomatically: false,
        activityType: ActivityType.otherNavigation,
        allowBackgroundLocationUpdates: false, // 今回はフォアグラウンドのみ
        showBackgroundLocationIndicator: false,
      );
    }

    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
        intervalDuration: const Duration(seconds: 1),
      );
    }

    return const LocationSettings(
      accuracy: accuracy,
      distanceFilter: distanceFilter,
    );
  }

  @override
  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _controller.close();
  }
}
