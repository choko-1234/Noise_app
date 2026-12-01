import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:web/web.dart' as web;

/// ブラウザ版の振動と効果音。
///
/// ★ ブラウザは、ユーザーが一度も画面に触れていないページの音を鳴らさない。
///   標識で止まった瞬間はタイマーから鳴らすため、そのままでは無音になる。
///   Web Audio の AudioContext を最初のタップで動かしておけば([unlock])、
///   以降はいつでも鳴らせる。
class WebFeedback {
  web.AudioContext? _context;
  web.AudioBuffer? _chime;

  web.AudioContext get _ctx => _context ??= web.AudioContext();

  Future<void> load(String assetKey) async {
    try {
      final data = await rootBundle.load(assetKey);
      final bytes = Uint8List.fromList(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      _chime = await _ctx.decodeAudioData(bytes.buffer.toJS).toDart;
    } catch (error) {
      debugPrint('効果音を読み込めませんでした: $error');
    }
  }

  /// タップの処理中に呼ぶ。音を鳴らせる状態にする。
  void unlock() {
    try {
      final ctx = _ctx;
      if (ctx.state == 'running') return;
      ctx.resume();
      // iPhone の Safari は、タップ中に実際に何か再生しないと解除されないことがある。
      // 1サンプルの無音を鳴らしておく。
      final silent = ctx.createBuffer(1, 1, 22050);
      final source = ctx.createBufferSource()..buffer = silent;
      source.connect(ctx.destination);
      source.start();
    } catch (error) {
      debugPrint('効果音の再生を許可できませんでした: $error');
    }
  }

  void playChime() {
    final chime = _chime;
    if (chime == null) return;
    try {
      final source = _ctx.createBufferSource()..buffer = chime;
      source.connect(_ctx.destination);
      source.start();
    } catch (error) {
      debugPrint('効果音を再生できませんでした: $error');
    }
  }

  /// 振動させる。Android の Chrome などで効く。
  /// iPhone のブラウザは振動の機能を持たないので、何も起きない。
  void vibrate(List<int> pattern) {
    try {
      web.window.navigator.vibrate(pattern.map((ms) => ms.toJS).toList().toJS);
    } catch (_) {
      // 対応していないブラウザでは黙って何もしない。
    }
  }
}
