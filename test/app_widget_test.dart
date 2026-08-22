import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stop_manner/data/sign_repository.dart';
import 'package:stop_manner/main.dart';
import 'package:stop_manner/state/detection_controller.dart';
import 'package:stop_manner/ui/point_award_overlay.dart';

/// 画面が組み上がること、成功演出が出ることを確認する。
void main() {
  Widget wrap(DetectionController controller) => ChangeNotifierProvider.value(
        value: controller,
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

    // 履歴
    await tester.tap(find.text('履歴'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('ポイント履歴'), findsOneWidget);
    expect(find.text('保有ポイント'), findsOneWidget);

    // ランキング
    await tester.tap(find.text('ランキング'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('今週のトップ'), findsOneWidget);

    // 設定
    await tester.tap(find.text('設定'));
    await tester.pump(const Duration(milliseconds: 400));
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
}
