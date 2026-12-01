/// レンタサイクル(モック)の料金と割引の設定。
///
/// 値はすべて発表用の仮の値。検知のしきい値(detection_config.dart)と同じく、
/// 料金まわりはこのファイルだけ触れば変えられるようにしてある。
abstract final class RentalConfig {
  /// 基本料金。[fareUnit] ごとにこの額がかかる(切り上げ)。
  static const int farePerUnitYen = 300;
  static const Duration fareUnit = Duration(minutes: 30);

  /// 1pt を何円の割引に換えるか。
  static const int yenPerPoint = 1;

  /// 割引の上限(料金に対する割合)。
  ///
  /// ★ 固定額ではなく割合にしている。長く乗るほど料金も標識も増えるので、
  ///   上限も一緒に伸びる。固定額だと長時間の利用で割引がほぼ効かなくなる。
  ///   上限を超えた分は捨てずにポイントとして次回へ持ち越す。
  ///   捨てると「上限に届いたらもう止まらなくていい」になってしまう。
  static const double discountCapRate = 0.20;

  /// 近くのポート(モック)を置く距離 [m]。現在地からこの距離に1つずつ置く。
  ///
  /// 1つ目はすぐ目の前に置き、アプリを開いたその場で借りられるようにする。
  /// ポートはこのアプリの主張ではないので、探して歩かせる必要はない。
  static const List<double> mockPortDistancesMeters = [8, 300, 600];

  /// 現在地がポートの基準点からこれ以上離れたら、ポートを置き直す [m]。
  static const double mockPortReanchorMeters = 2000;
}
