import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../config/detection_config.dart';
import 'web_feedback_stub.dart'
    if (dart.library.js_interop) 'web_feedback_web.dart';

/// 振動と効果音の再生をまとめる。
///
/// 判定ロジックからは「コーンに入った / 出た / 成功した」だけを伝えてもらい、
/// 鳴らし方(繰り返し間隔・強さ)はここに閉じ込める。
class FeedbackPlayer {
  FeedbackPlayer({this.onVibrate});

  /// バイブを鳴らした瞬間に呼ばれる。
  /// 加速度センサーのバッファを捨てさせるために使う。
  final VoidCallback? onVibrate;

  AudioPlayer? _player;

  /// ブラウザ版の振動と効果音。アプリ版では何もしない。
  final WebFeedback _web = WebFeedback();
  Timer? _pulseTimer;
  bool _audioReady = false;

  bool soundEnabled = true;
  bool vibrationEnabled = true;

  /// ★ AudioPlayer はコンストラクタの中で非同期にプラグインを初期化する。
  ///   実装のない環境(flutter test のホスト実行など)で作ると、
  ///   initialize() の try/catch では捕まえられない非同期例外になる。
  ///   作る前に弾く。
  static bool get _platformSupported {
    if (kIsWeb) return true;
    return Platform.isAndroid || Platform.isIOS;
  }

  Future<void> initialize() async {
    if (kIsWeb) {
      // ブラウザでは audioplayers を使わず Web Audio で鳴らす(web_feedback_web.dart)。
      await _web.load('assets/${DetectionConfig.successSoundAsset}');
      return;
    }

    if (!_platformSupported) {
      debugPrint('この環境では効果音を再生できません。振動のみで動作します。');
      return;
    }

    try {
      final player = _player = AudioPlayer();
      // iOS の消音スイッチを無視して鳴らす。既定の設定だとサイレント時に無音になる。
      await player.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
          android: AudioContextAndroid(
            usageType: AndroidUsageType.notification,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );
      await player.setReleaseMode(ReleaseMode.stop);
      // 初回再生の遅延をなくすため、先に読み込んでおく。
      await player.setSource(AssetSource(DetectionConfig.successSoundAsset));
      _audioReady = true;
    } catch (error) {
      // 音が出せなくても判定と振動は動かす。
      debugPrint('効果音を初期化できませんでした: $error');
    }
  }

  /// ブラウザ版で、ユーザーのタップの処理中に呼ぶ。以降は効果音を鳴らせる。
  void unlockForWeb() {
    if (kIsWeb) _web.unlock();
  }

  /// コーンに入っている間、一定間隔でバイブを鳴らし続ける。
  /// 既に鳴らしている場合は何もしない(標識が変わっても鳴らし直さない)。
  void startConePulse() {
    if (_pulseTimer != null) return;
    _pulse(); // 入った瞬間に1発目
    _pulseTimer = Timer.periodic(
      DetectionConfig.conePulseInterval,
      (_) => _pulse(),
    );
  }

  /// コーンを出た / 停止に成功したときに止める。
  void stopConePulse() {
    _pulseTimer?.cancel();
    _pulseTimer = null;
  }

  bool get isPulsing => _pulseTimer != null;

  void _pulse() {
    if (!vibrationEnabled) return;
    // ★ HapticFeedback.vibrate は iOS で通知と同じ「ブルッ」を鳴らす。
    //   heavyImpact などの Taptic Engine 系は手に持っていないと気づけない。
    if (kIsWeb) {
      _web.vibrate(const [200]);
    } else {
      HapticFeedback.vibrate();
    }
    onVibrate?.call();
  }

  /// 停止成功時。パルスを止めてから、音と1発の振動で知らせる。
  void playSuccess() {
    stopConePulse();

    if (vibrationEnabled) {
      if (kIsWeb) {
        _web.vibrate(const [120, 80, 120]);
      } else {
        HapticFeedback.heavyImpact();
      }
      onVibrate?.call();
    }

    if (kIsWeb) {
      if (soundEnabled) _web.playChime();
      return;
    }

    final player = _player;
    if (soundEnabled && _audioReady && player != null) {
      // 直前の再生が残っていても頭から鳴らす。
      player.stop().then((_) => player.resume()).catchError((Object error) {
        debugPrint('効果音を再生できませんでした: $error');
      });
    }
  }

  Future<void> dispose() async {
    stopConePulse();
    await _player?.dispose();
    _player = null;
  }
}
