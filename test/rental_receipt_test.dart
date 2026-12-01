import 'package:flutter_test/flutter_test.dart';
import 'package:stop_manner/models/rental.dart';
import 'package:stop_manner/models/stop_sign.dart';

/// 返却時の精算。料金の切り上げ、割引の上限(料金の20%)、持ち越し、
/// 「もらい損ね」が上限で頭打ちになることを固定する。
void main() {
  final sign = StopSign(id: 0, lat: 33.574, lon: 130.244, dirLat: 33.5739, dirLon: 130.244);
  const port = RentalPort(id: 0, name: 'テストポート', lat: 0, lon: 0, bikesAvailable: 1);
  final start = DateTime(2026, 10, 24, 10);

  List<PassEvent> passes({required int stopped, required int missed}) => [
        for (var i = 0; i < stopped; i++)
          PassEvent(sign: sign, at: start, stopped: true),
        for (var i = 0; i < missed; i++)
          PassEvent(sign: sign, at: start, stopped: false),
      ];

  RentalReceipt receipt({
    Duration used = const Duration(minutes: 25),
    required int stopped,
    required int missed,
    int? earned,
  }) =>
      RentalReceipt.compute(
        from: port,
        to: port,
        startedAt: start,
        endedAt: start.add(used),
        passes: passes(stopped: stopped, missed: missed),
        earnedPoints: earned ?? stopped * 10,
      );

  group('料金', () {
    test('30分ごとに300円。切り上げで、最低1単位', () {
      expect(RentalReceipt.fareFor(Duration.zero), 300);
      expect(RentalReceipt.fareFor(const Duration(minutes: 30)), 300);
      expect(RentalReceipt.fareFor(const Duration(minutes: 30, seconds: 1)), 600);
      expect(RentalReceipt.fareFor(const Duration(minutes: 95)), 1200);
    });

    test('上限は料金の20%', () {
      expect(RentalReceipt.capFor(300), 60);
      expect(RentalReceipt.capFor(600), 120);
    });
  });

  test('上限に届かなければ、獲得分がそのまま割引になる', () {
    final r = receipt(stopped: 4, missed: 2);

    expect(r.encounteredCount, 6);
    expect(r.stoppedCount, 4);
    expect(r.missedCount, 2);
    expect(r.discountYen, 40);
    expect(r.payYen, 260);
    expect(r.carriedOverPoints, 0);
    expect(r.missedOpportunityYen, 20);
  });

  test('上限を超えた分はポイントで持ち越し、もらい損ねは出さない', () {
    final r = receipt(stopped: 7, missed: 1);

    expect(r.discountYen, 60);
    expect(r.pointsUsed, 60);
    expect(r.carriedOverPoints, 10);
    expect(r.missedOpportunityYen, 0,
        reason: '上限に届いているので、止まっていても割引は増えなかった');
    expect(r.payYen, 240);
  });

  test('もらい損ねは上限までの残りで頭打ちになる', () {
    final r = receipt(stopped: 5, missed: 3);

    expect(r.discountYen, 50);
    expect(r.missedOpportunityYen, 10, reason: '3か所×10円=30円ではなく、上限60円までの残り10円');
  });

  test('長く乗れば上限も伸びる', () {
    final r = receipt(used: const Duration(minutes: 50), stopped: 9, missed: 0);

    expect(r.fareYen, 600);
    expect(r.capYen, 120);
    expect(r.discountYen, 90);
    expect(r.carriedOverPoints, 0);
  });

  test('クールダウン中の再訪は止まれても割引にならない', () {
    final r = receipt(stopped: 2, missed: 0, earned: 0);

    expect(r.stoppedCount, 2);
    expect(r.discountYen, 0);
    expect(r.payYen, 300);
  });

  test('標識に一度も近づかなければ、割引ももらい損ねもない', () {
    final r = receipt(stopped: 0, missed: 0);

    expect(r.encounteredCount, 0);
    expect(r.discountYen, 0);
    expect(r.missedOpportunityYen, 0);
    expect(r.payYen, 300);
  });
}
