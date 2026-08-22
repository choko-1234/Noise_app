import 'package:flutter_test/flutter_test.dart';
import 'package:stop_manner/config/detection_config.dart';
import 'package:stop_manner/logic/approach_tracker.dart';

void main() {
  late ApproachTracker tracker;

  setUp(() => tracker = ApproachTracker());

  test('正走: 標識に近づいていけば有効になる', () {
    // 15m のコーン端から入って標識へ寄っていく。
    expect(tracker.update(15.0), isFalse, reason: '入った直後はまだ判断できない');
    expect(tracker.update(13.0), isFalse, reason: '2m ではまだ足りない');
    expect(tracker.update(11.0), isTrue, reason: '4m 縮んだので有効');
  });

  test('逆走: 標識を通過してから領域に入ると、ずっと無効のまま', () {
    // 標識のすぐ横から入って、離れていく一方。
    expect(tracker.update(1.0), isFalse);
    expect(tracker.update(4.0), isFalse);
    expect(tracker.update(8.0), isFalse);
    expect(tracker.update(12.0), isFalse);
    expect(tracker.update(15.0), isFalse);
  });

  test('逆走中に GPS が揺れて少し戻っても、しきい値未満なら無効のまま', () {
    tracker.update(1.0);
    tracker.update(10.0);
    // 揺れで 2m 戻る。margin(3m) 未満なので有効化しない。
    expect(tracker.update(8.0), isFalse);
  });

  test('一度有効になったら、停止中の揺れで距離が開いても下がらない', () {
    tracker.update(15.0);
    expect(tracker.update(10.0), isTrue);

    // 止まったまま GPS が揺れて、最大距離が更新されていく。
    expect(tracker.update(16.0), isTrue);
    expect(tracker.update(17.0), isTrue);
  });

  test('高速接近で1発目がすでに標識寄りでも、そこから縮めば有効になる', () {
    // 1秒間隔の fix なら、コーン内の1発目が 8m ということもある。
    expect(tracker.update(8.0), isFalse);
    expect(tracker.update(2.0), isTrue);
  });

  test('reset で訪問をやり直せる', () {
    tracker.update(15.0);
    expect(tracker.update(5.0), isTrue);

    tracker.reset();
    expect(tracker.isEngaged, isFalse);
    expect(tracker.maxDistance, isNull);
  });

  test('しきい値ちょうどでも有効になる', () {
    tracker.update(10.0);
    expect(
      tracker.update(10.0 - DetectionConfig.approachMarginMeters),
      isTrue,
    );
  });
}
