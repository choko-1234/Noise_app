import 'package:flutter/material.dart';

/// アプリ全体の配色。
///
/// しきい値を detection_config.dart に集約しているのと同じ理由で、
/// 色もここだけを見れば分かるようにしてある。
abstract final class AppColors {
  // ── ブランド(緑) ──
  static const brand = Color(0xFF059669);
  static const brandLight = Color(0xFF34D399);

  /// グラデーションの終端。緑から少し青に振る。
  static const brandDeep = Color(0xFF0D9488);

  /// 淡い面(ハイライト行の背景)。
  static const brandPale = Color(0xFFECFDF5);
  static const brandBorder = Color(0xFFA7F3D0);

  /// 加点演出のグロー。const で使うため alpha 込みで持つ。
  static const brandGlow = Color(0x8010B981);

  /// ボタンの塗り。ブランドより少し深く落ち着いた緑。
  static const brandButton = Color(0xFF16805F);

  // ── 面と背景(参考デザインの淡いミント) ──
  /// 画面の地の色。
  static const canvas = Color(0xFFF3FAF6);

  /// 背景グラデーションの上端・下端。
  static const canvasTop = Color(0xFFE3F4EC);
  static const canvasBottom = Color(0xFFF8FCFA);

  /// タブの選択中・小さな札の面。
  static const mint = Color(0xFFDDF3E9);

  /// カードの柔らかい影(緑み)。
  static const cardShadow = Color(0x1A0F5132);

  /// 本文の濃い色。真っ黒ではなく緑みのある墨色。
  static const ink = Color(0xFF15302A);

  /// トロフィーなどの金色。
  static const gold = Color(0xFFF2B01E);

  // ── 検知フローの状態 ──
  // 進行につれて 青 → 橙 → 黄 → 緑。色相で切り替えるのは、
  // 濃淡だけだと屋外の直射日光下で見分けがつかないため。
  static const waiting = Color(0xFF9E9E9E);
  static const scanning = Color(0xFF2563EB);
  static const approaching = Color(0xFFEA580C);
  static const stopping = Color(0xFFCA8A04);
  static const success = brand;

  // ── 返却レポートの「もらい損ね」 ──
  // 赤にすると違反を責める画面に見えるので、接近中と同じ橙の淡い面にする。
  static const missed = approaching;
  static const missedPale = Color(0xFFFFF7ED);
  static const missedBorder = Color(0xFFFED7AA);

  // ── 情報表示(青) ──
  static const info = Color(0xFF2563EB);
  static const infoPale = Color(0xFFEFF6FF);
  static const infoBorder = Color(0xFFBFDBFE);

  // ── 地図上の標識マーカー ──
  // マーカー本体は実物の標識画像で、塗りは変えない。
  // ここにあるのは、そのまわりに足す強調表示の色だけ。

  /// 判定中の標識の背後に敷くグロー。
  static const signActive = approaching;

  /// 獲得済みバッジ。
  static const signAwarded = brand;

  // ── 文字・面 ──
  static const textMuted = Color(0xFF64748B);
  static const textFaint = Color(0xFF94A3B8);

  /// 無地のチップ・アバターの塗り。
  static const fill = Color(0xFFE2E8F0);

  /// カードの輪郭。
  static const border = Color(0xFFE2E8F0);

  /// 区切り線・シートのつまみ。
  static const divider = Color(0xFFCBD5E1);

  /// 地図が出せないときの全面背景。
  static const scrim = Color(0xFF0F172A);

  static const warning = Color(0xFFEF6C00);

  /// 加点演出の粒。
  static const confetti = [
    Color(0xFF34D399),
    Color(0xFFFBBF24),
    Color(0xFF60A5FA),
    Color(0xFFF472B6),
  ];
}
