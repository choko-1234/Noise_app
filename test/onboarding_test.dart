import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stop_manner/config/detection_config.dart';
import 'package:stop_manner/data/sign_repository.dart';
import 'package:stop_manner/location/simulated_location_source.dart';
import 'package:stop_manner/logic/geo.dart';
import 'package:stop_manner/main.dart';
import 'package:stop_manner/models/rider_fix.dart';
import 'package:stop_manner/state/app_tab_controller.dart';
import 'package:stop_manner/state/detection_controller.dart';
import 'package:stop_manner/state/onboarding_controller.dart';
import 'package:stop_manner/state/rental_controller.dart';
import 'package:stop_manner/state/tutorial_controller.dart';
import 'package:stop_manner/data/point_store.dart';
import 'package:stop_manner/ui/common/app_surfaces.dart';
import 'package:stop_manner/ui/onboarding/tutorial_overlay.dart';
import 'package:stop_manner/ui/point_award_overlay.dart';
import 'package:stop_manner/ui/onboarding/tutorial_targets.dart';

/// 初回起動(モード選択)と、スポットライト付きチュートリアルの一連の流れ。
void main() {
  late SignRepository repo;

  setUpAll(() {
    repo = SignRepository.parseCsv(
        File('assets/stop_signs_nishiku.csv').readAsStringSync());
  });

  // スポットライトは毎フレーム対象を測り直すので pumpAndSettle は終わらない。
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// 標識の下流側 60m にいることにする。ポート一覧と最寄りの標識が引ける。
  void feedFix(DetectionController controller) {
    final sign = repo.signs.first;
    final p = offsetLatLng(sign.lat, sign.lon, sign.travelBearingDeg, 60);
    controller.debugFeedFix(RiderFix(
      lat: p.lat,
      lon: p.lon,
      speedMps: 4,
      accuracyMeters: 5,
      timestamp: DateTime.now(),
    ));
  }

  Future<
      ({
        DetectionController detection,
        OnboardingController onboarding,
        AppTabController tabs,
        TutorialController tutorial,
      })> pumpApp(WidgetTester tester, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final onboarding = await OnboardingController.load();
    final detection = DetectionController(repository: repo)..toggleMap();
    final tabs = AppTabController();
    late TutorialController tutorial;

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: onboarding),
        ChangeNotifierProvider.value(value: tabs),
        ChangeNotifierProvider.value(value: detection),
        ChangeNotifierProvider(create: (_) => RentalController(detection)),
        ChangeNotifierProvider(
          create: (context) => tutorial = TutorialController(
            detection,
            context.read<RentalController>(),
            tabs,
            onboarding,
          ),
          lazy: false,
        ),
      ],
      child: MaterialApp(
        builder: (context, child) => TutorialOverlay(child: child!),
        home: const RootScreen(),
      ),
    ));
    await tester.pump();
    return (
      detection: detection,
      onboarding: onboarding,
      tabs: tabs,
      tutorial: tutorial,
    );
  }

  test('選んだモードとチュートリアルの完了は端末に保存される', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await OnboardingController.load();
    expect(first.hasChosenMode, isFalse);
    expect(first.mode, LocationSourceKind.simulator);
    expect(first.tutorialDone, isFalse);

    await first.saveMode(LocationSourceKind.gps);
    await first.setTutorialDone(true);

    final reopened = await OnboardingController.load();
    expect(reopened.hasChosenMode, isTrue);
    expect(reopened.mode, LocationSourceKind.gps);
    expect(reopened.tutorialDone, isTrue);
  });

  testWidgets('初回は起動画面 → はじめる → モード選択、デモを選ぶとチュートリアルが始まる',
      (tester) async {
    final app = await pumpApp(tester, {});

    // 起動画面の絵(welcome_hero.png)が出て、その上に「はじめる」が載る。
    expect(find.text('はじめる'), findsOneWidget);
    await tester.tap(find.text('はじめる'));
    await settle(tester);
    expect(find.text('どちらで体験しますか？'), findsOneWidget);

    await tester.tap(find.text('デモで体験する'));
    await settle(tester);

    expect(app.onboarding.hasChosenMode, isTrue);
    // モード選択は閉じて、タブの画面に戻っている。
    expect(find.text('どちらで体験しますか？'), findsNothing);
    expect(find.byKey(TutorialTargets.rentTab), findsOneWidget);
    expect(app.tutorial.step, TutorialStep.openRentTab);
    expect(find.text('まずは自転車を借りよう'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('2回目以降はモード選択を出さない', (tester) async {
    final app = await pumpApp(tester, {
      'onboarding.mode': 'simulator',
      'onboarding.tutorialDone': true,
    });

    expect(find.text('どちらで体験しますか？'), findsNothing);
    expect(app.tutorial.isActive, isFalse);
    expect(find.byKey(TutorialTargets.rentTab), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('スポットライトに沿って 借りる → 止まる → 返す まで進められる', (tester) async {
    final app = await pumpApp(tester, {'onboarding.mode': 'simulator'});
    feedFix(app.detection);
    app.tutorial.start();
    await settle(tester);

    // 1. 借りるタブ
    expect(app.tutorial.step, TutorialStep.openRentTab);
    // 照らしていない場所(設定タブ)は押せない。
    await tester.tap(find.text('設定'), warnIfMissed: false);
    await settle(tester);
    expect(app.tabs.index, AppTabController.home);

    await tester.tap(find.byKey(TutorialTargets.rentTab));
    await settle(tester);

    // 2. 目の前のポート(1つ目は 8m 先)
    expect(app.tutorial.step, TutorialStep.pickPort);
    expect(find.text('8 m ・ 空き 8台'), findsOneWidget);
    expect(find.text('ポートと自転車は体験用の見本です'), findsOneWidget);
    await tester.tap(find.descendant(
      of: find.byKey(TutorialTargets.firstPort),
      matching: find.widgetWithText(FilledButton, '借りる'),
    ));
    await settle(tester);

    // 3. ロック解除(シートの中のボタンも照らせる)
    expect(app.tutorial.step, TutorialStep.unlock);
    await tester.tap(find.byKey(TutorialTargets.unlockButton));
    await settle(tester);

    // 4. ホームへ
    expect(app.tutorial.step, TutorialStep.goHome);
    expect(app.detection.rideActive, isTrue);
    await tester.tap(find.byKey(TutorialTargets.homeTab));
    await settle(tester);

    // 5. 状態の説明 → 走る。説明を読んでいる間、デモの自転車は出発地点で待つ。
    expect(app.tutorial.step, TutorialStep.statusIntro);
    expect(app.detection.simulator.isHolding, isTrue);
    await tester.tap(find.text('次へ'));
    await settle(tester);
    expect(app.tutorial.step, TutorialStep.rideAndStop);
    expect(app.detection.simulator.isHolding, isFalse);

    // 6. 止まってポイントが入る。演出が終わってから説明に進む。
    app.detection.debugForceSuccess();
    await tester.pump();
    expect(app.tutorial.step, TutorialStep.rideAndStop);
    await tester.runAsync(() => Future<void>.delayed(
        DetectionConfig.successOverlayDuration + const Duration(milliseconds: 200)));
    feedFix(app.detection); // 判定の更新(本来は 100ms ごとのタイマー)
    await settle(tester);
    expect(app.tutorial.step, TutorialStep.pointsEarned);
    expect(find.text('ポイントがたまりました'), findsOneWidget);

    // 7. 返却へ
    await tester.tap(find.text('次へ'));
    await settle(tester);
    expect(app.tutorial.step, TutorialStep.openRentTabForReturn);
    await tester.tap(find.byKey(TutorialTargets.rentTab));
    await settle(tester);
    expect(app.tutorial.step, TutorialStep.pressReturn);
    await tester.tap(find.byKey(TutorialTargets.returnButton));
    await settle(tester);
    expect(app.tutorial.step, TutorialStep.pickReturnPort);
    await tester.tap(find.byKey(TutorialTargets.firstReturnPort));
    await settle(tester);

    // 8. 返却レポートで締める
    expect(find.text('返却完了'), findsOneWidget);
    expect(app.tutorial.step, TutorialStep.summary);
    expect(app.detection.rideActive, isFalse);
    await tester.tap(find.text('はじめる'));
    await settle(tester);

    expect(app.tutorial.isActive, isFalse);
    expect(app.onboarding.tutorialDone, isTrue);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ログアウトすると全部初期化され、起動画面に戻る', (tester) async {
    final app = await pumpApp(tester, {
      'onboarding.mode': 'simulator',
      'onboarding.tutorialDone': true,
    });
    feedFix(app.detection);
    final rental = tester
        .element(find.byType(RootScreen))
        .read<RentalController>();
    final startPoints = app.detection.pointStore.totalPoints;

    // 借りて、ポイントを得た状態から始める。
    // (地図を出すとテストでは地図タイルを読みに行けないので、地図は消したまま)
    rental.rent(rental.nearbyPorts().first.port);
    app.detection.debugForceSuccess();
    await settle(tester);
    expect(rental.isRiding, isTrue);
    expect(app.detection.pointStore.totalPoints, startPoints + 10);

    // 設定 → ログアウト → 確認
    await tester.tap(find.text('設定'));
    await settle(tester);
    // タブバーの裏に隠れないよう、画面の上側へ寄せてから押す。
    await tester.scrollUntilVisible(find.text('ログアウト'), 200);
    await tester.ensureVisible(find.text('ログアウト'));
    await settle(tester);
    await tester.tap(find.text('ログアウト'));
    await settle(tester);
    expect(find.text('ログアウトしますか？'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'ログアウト'));
    await settle(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await settle(tester);

    expect(find.text('はじめる'), findsOneWidget, reason: '起動画面に戻る');
    expect(app.onboarding.hasChosenMode, isFalse);
    expect(app.onboarding.tutorialDone, isFalse);
    expect(rental.isRiding, isFalse);
    expect(app.detection.rideActive, isFalse);
    expect(app.detection.pointStore.totalPoints, 120, reason: '見本の残高に戻る');
    expect(app.detection.pointStore.sessionStopCount, 0);
    expect(app.detection.sourceKind, LocationSourceKind.simulator);
    expect(app.tabs.index, AppTabController.home);
    expect(app.tutorial.isActive, isFalse);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ポイント獲得の演出に、トロフィーと文言が出る', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PointAwardOverlay(
          award: PointAward(
            signId: 1,
            points: 10,
            at: DateTime.now(),
            lat: 0,
            lon: 0,
          ),
          sign: null,
          totalPoints: 130,
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 1700));

    expect(find.text('一時停止ボーナス'), findsOneWidget);
    expect(find.text('安全な運転、素晴らしいです！'), findsOneWidget);
    expect(find.text('合計 130 pt'), findsOneWidget);
    expect(find.byType(AppIllustration), findsOneWidget);
  });

  testWidgets('スキップすると終わり、完了として保存される', (tester) async {
    final app = await pumpApp(tester, {'onboarding.mode': 'simulator'});
    app.tutorial.start();
    await settle(tester);

    await tester.tap(find.text('スキップ'));
    await settle(tester);

    expect(app.tutorial.isActive, isFalse);
    expect(app.onboarding.tutorialDone, isTrue);
    expect(find.text('まずは自転車を借りよう'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  test('シミュレータは借りるまで出発地点で止まって待ち、借りたら走り出す', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final sim = SimulatedLocationSource();
    addTearDown(sim.dispose);
    final fixes = <RiderFix>[];
    sim.fixes.listen(fixes.add);

    await sim.hold();
    await sim.start();
    await Future<void>.delayed(const Duration(milliseconds: 2300));

    expect(fixes.length, greaterThanOrEqualTo(2), reason: '待機中も位置を流し続ける');
    expect(fixes.map((f) => (f.lat, f.lon)).toSet().length, 1,
        reason: '待機中は動かない');
    expect(fixes.every((f) => f.speedMps == 0), isTrue);

    final start = fixes.first;
    fixes.clear();
    await sim.play();
    await Future<void>.delayed(const Duration(milliseconds: 2300));

    expect(fixes.length, greaterThanOrEqualTo(2));
    expect(haversineMeters(start.lat, start.lon, fixes.last.lat, fixes.last.lon),
        greaterThan(5), reason: '走り出したら位置が進む');
  });
}
