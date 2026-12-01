import 'dart:math' as math;

import '../config/detection_config.dart';
import '../config/rental_config.dart';
import 'stop_sign.dart';

/// 一時停止標識を1回通り過ぎた結果。
///
/// 正しい向きで標識に近づいた訪問だけを数える。逆走は含まない。
class PassEvent {
  const PassEvent({
    required this.sign,
    required this.at,
    required this.stopped,
  });

  final StopSign sign;
  final DateTime at;

  /// 3秒止まれたか。クールダウン中でポイントが入らなかった場合も true。
  final bool stopped;
}

/// レンタサイクルのポート(モック)。
class RentalPort {
  const RentalPort({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    required this.bikesAvailable,
  });

  final int id;
  final String name;
  final double lat;
  final double lon;
  final int bikesAvailable;
}

/// 1回の利用の精算結果。返却画面はこれだけを見て描く。
class RentalReceipt {
  RentalReceipt._({
    required this.from,
    required this.to,
    required this.startedAt,
    required this.endedAt,
    required this.passes,
    required this.earnedPoints,
    required this.fareYen,
    required this.capYen,
    required this.discountYen,
    required this.pointsUsed,
  });

  /// [earnedPoints] は利用中に実際に入ったポイント。
  /// 止まれた数 × 10 とは限らない(クールダウン中の再訪では 0)。
  factory RentalReceipt.compute({
    required RentalPort from,
    required RentalPort to,
    required DateTime startedAt,
    required DateTime endedAt,
    required List<PassEvent> passes,
    required int earnedPoints,
  }) {
    final fare = fareFor(endedAt.difference(startedAt));
    final cap = capFor(fare);
    final discount = math.min(earnedPoints * RentalConfig.yenPerPoint, cap);

    return RentalReceipt._(
      from: from,
      to: to,
      startedAt: startedAt,
      endedAt: endedAt,
      passes: List.unmodifiable(passes),
      earnedPoints: earnedPoints,
      fareYen: fare,
      capYen: cap,
      discountYen: discount,
      pointsUsed: discount ~/ RentalConfig.yenPerPoint,
    );
  }

  /// 利用時間に対する料金。単位時間ごとに切り上げ、最低1単位。
  static int fareFor(Duration used) {
    final unitMs = RentalConfig.fareUnit.inMilliseconds;
    final units = math.max(1, (used.inMilliseconds / unitMs).ceil());
    return units * RentalConfig.farePerUnitYen;
  }

  /// 料金に対する割引の上限。
  static int capFor(int fareYen) =>
      (fareYen * RentalConfig.discountCapRate).floor();

  final RentalPort from;
  final RentalPort to;
  final DateTime startedAt;
  final DateTime endedAt;
  final List<PassEvent> passes;
  final int earnedPoints;

  final int fareYen;
  final int capYen;
  final int discountYen;

  /// 割引に換えたポイント。残高から差し引く。
  final int pointsUsed;

  Duration get duration => endedAt.difference(startedAt);

  int get encounteredCount => passes.length;
  int get stoppedCount => passes.where((p) => p.stopped).length;
  int get missedCount => encounteredCount - stoppedCount;

  List<PassEvent> get missedPasses =>
      passes.where((p) => !p.stopped).toList(growable: false);

  /// 上限を超えて割引に使えなかった分。次回へ持ち越す。
  int get carriedOverPoints => earnedPoints - pointsUsed;

  /// 止まれなかった分を止めていたら、あと何円引けたか。
  ///
  /// 上限までの残りで頭打ちにする。上限に届いていたら 0。
  /// 「止まっていても割引は増えなかった」のに損したように見せないため。
  int get missedOpportunityYen => math.min(
        missedCount * DetectionConfig.pointsPerStop * RentalConfig.yenPerPoint,
        capYen - discountYen,
      );

  int get payYen => fareYen - discountYen;
}
