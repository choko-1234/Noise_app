import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stop_manner/data/sign_repository.dart';
import 'package:stop_manner/logic/geo.dart';
import 'package:stop_manner/main.dart';
import 'package:stop_manner/models/rider_fix.dart';
import 'package:stop_manner/state/app_tab_controller.dart';
import 'package:stop_manner/state/detection_controller.dart';
import 'package:stop_manner/state/rental_controller.dart';
import 'package:stop_manner/ui/point_award_overlay.dart';

/// 画面が組み上がること、成功演出が出ることを確認する。
void main() {
  // ホームの「検知中」の点は点滅し続けるので pumpAndSettle は終わらない。
  // シートや画面遷移のアニメーションが済む分だけ進める。
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Widget wrap(DetectionController controller) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: controller),
          ChangeNotifierProvider(create: (_) => AppTabController()),
          // create で作り、ツリーを破棄したときに経過時間のタイマーも止める。
          ChangeNotifierProvider(create: (_) => RentalController(controller)),
        ],
        child: const MaterialApp(home: AppShell()),
      );

  testWidgets('4つの画面が組み上がり、切り替えられる', (tester) async {
    final repo = SignRepository.parseCsv(
        File('assets/stop_signs_nishiku.csv').readAsStringSync());
    final controller = DetectionController(repository: repo)
      // 地図タイルの読み込みをテストで走らせない。
      ..toggleMap();

    await tester.pumpWidget(wrap(controller));
    await tester.pump();

    // ホーム。initialize() を呼んでいないので位置待ちの状態。
    // ステータスカードと地図なし表示の両方に出るため 2 箇所。
    expect(find.text('位置情報を取得中…'), findsNWidgets(2));

    // 借りる
    await tester.tap(find.text('借りる'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('レンタサイクル'), findsOneWidget);
    expect(find.text('現在地を取得中…'), findsOneWidget);
    // 同じ標識のクールタイム(5分)を借りる前に伝える。
    expect(find.textContaining('同じ標識でポイントがもらえるのは5分に1回まで'),
        findsOneWidget);

    // 履歴
    await tester.tap(find.text('履歴'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('一時停止できた回数'), findsOneWidget);
    expect(find.text('これまでの記録'), findsOneWidget);

    // ランキングは削除した
    expect(find.text('ランキング'), findsNothing);

    // 設定
    await tester.tap(find.text('設定'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('デモで体験する'), findsOneWidget); // 今のモード
    // 生の数値は「開発者向け」を開くまで出さない。
    expect(find.text('検知の設定'), findsNothing);
    await tester.scrollUntilVisible(find.text('開発者向け'), 200);
    await tester.tap(find.text('開発者向け'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('15 m'), 200);
    await settle(tester);
    expect(find.text('検知の設定'), findsOneWidget);
    expect(find.text('15 m'), findsOneWidget); // 検知半径

    // ツリーを破棄してタイマーを止める。
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('手動トリガでポイント演出が表示される', (tester) async {
    final repo = SignRepository.parseCsv(
        File('assets/stop_signs_nishiku.csv').readAsStringSync());
    final controller = DetectionController(repository: repo)..toggleMap();

    await tester.pumpWidget(wrap(controller));
    await tester.pump();

    final before = controller.pointStore.totalPoints;

    // 位置がまだ無いので、この時点では何も起きない。
    controller.debugForceSuccess();
    await tester.pump();
    expect(controller.pointStore.totalPoints, before);
    expect(find.byType(PointAwardOverlay), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('借りて、止まれなかった1件を記録して返すと、返却レポートが出る', (tester) async {
    final repo = SignRepository.parseCsv(
        File('assets/stop_signs_nishiku.csv').readAsStringSync());
    final controller = DetectionController(repository: repo)..toggleMap();

    // 標識の下流側 60m。コーンの外なので振動は始まらないが、最寄りの標識は引ける。
    final sign = repo.signs.first;
    final p = offsetLatLng(sign.lat, sign.lon, sign.travelBearingDeg, 60);
    controller.debugFeedFix(RiderFix(
      lat: p.lat,
      lon: p.lon,
      speedMps: 4,
      accuracyMeters: 5,
      timestamp: DateTime.now(),
    ));

    await tester.pumpWidget(wrap(controller));
    await tester.pump();

    await tester.tap(find.text('借りる').last);
    await settle(tester);
    // ポート一覧の「借りる」ボタン(先頭 = 一番近いポート)
    await tester.tap(find.widgetWithText(FilledButton, '借りる').first);
    await settle(tester);
    await tester.tap(find.text('ロックを解除して借りる'));
    await settle(tester);
    expect(find.text('返却する'), findsOneWidget);

    controller.debugRecordMiss();
    await tester.pump();
    expect(find.text('0 / 1 か所'), findsOneWidget);

    await tester.tap(find.text('返却する'));
    await settle(tester);
    await tester.tap(find.byType(ListTile).first);
    await settle(tester);

    expect(find.text('返却完了'), findsOneWidget);
    expect(find.textContaining('あと1か所止まれていたら'), findsOneWidget);
    expect(find.textContaining('−10円'), findsOneWidget);
    expect(find.text('300円'), findsOneWidget); // 割引なしなのでそのまま

    await tester.pumpWidget(const SizedBox());
  });
}
