import 'package:flutter/widgets.dart';

import '../data/point_store.dart';
import '../ui/onboarding/tutorial_targets.dart';
import 'app_tab_controller.dart';
import 'detection_controller.dart';
import 'onboarding_controller.dart';
import 'rental_controller.dart';

/// チュートリアルの手順。借りる → 走って止まる → 返す、の順に案内する。
enum TutorialStep {
  openRentTab,
  pickPort,
  unlock,
  goHome,
  statusIntro,
  rideAndStop,
  pointsEarned,
  openRentTabForReturn,
  pressReturn,
  pickReturnPort,
  summary,
}

/// 1つの手順で画面に出すもの。
class TutorialStepSpec {
  const TutorialStepSpec({
    required this.title,
    required this.body,
    this.target,
    this.dim = true,
    this.nextLabel,
  });

  final String title;
  final String body;

  /// スポットライトを当てる場所。null なら切り抜かない。
  final GlobalKey? target;

  /// 対象以外を暗くして、触れないようにするか。
  ///
  /// 走っている間は暗くしない。地図を見たいし、実GPSでは自転車に乗っているため。
  final bool dim;

  /// 案内カードに「次へ」ボタンを出すときの文言。
  /// null なら、対象のボタンを押すと自動で次へ進む。
  final String? nextLabel;
}

/// チュートリアルの進行。
///
/// 手順の多くは「借りた」「タブを開いた」などアプリの状態の変化で自動的に進む。
/// 画面側はシートを開いた・閉じたときだけ知らせればよい。
class TutorialController extends ChangeNotifier {
  TutorialController(this._detection, this._rental, this._tabs, this._onboarding) {
    _tabs.addListener(_onTabs);
    _rental.addListener(_onRental);
    _detection.addListener(_onDetection);
    _wasRiding = _rental.isRiding;
  }

  final DetectionController _detection;
  final RentalController _rental;
  final AppTabController _tabs;
  final OnboardingController _onboarding;

  TutorialStep? _step;
  TutorialStep? get step => _step;
  bool get isActive => _step != null;

  /// 何番目の手順か(1始まり)と全体の数。案内カードの「3 / 11」に使う。
  int get stepNumber => (_step?.index ?? 0) + 1;
  int get stepCount => TutorialStep.values.length;

  bool _wasRiding = false;

  /// チュートリアル開始時点の最後の獲得。これと違う獲得が来たら「ポイントが入った」。
  PointAward? _awardBaseline;
  bool _awardPending = false;

  /// 最初から始める。乗っている途中なら、走るところから始める。
  void start() {
    _awardBaseline = _detection.lastAward;
    _awardPending = false;
    if (_rental.isRiding) {
      _step = TutorialStep.goHome;
      if (_tabs.index == AppTabController.home) _step = TutorialStep.statusIntro;
    } else {
      _step = TutorialStep.openRentTab;
      _tabs.select(AppTabController.home);
    }
    _syncSimulator();
    notifyListeners();
  }

  /// 途中でやめる、または最後まで終えた。次回からは出さない。
  void finish() {
    _step = null;
    _syncSimulator();
    _onboarding.setTutorialDone(true);
    notifyListeners();
  }

  /// 完了扱いにせず終える(ログアウト用)。次に起動画面から始めたら、また最初から出す。
  void stop() {
    _step = null;
    _awardPending = false;
    _syncSimulator();
    notifyListeners();
  }

  /// 「走ってみよう」の手順に来るまで、デモの自転車を出発地点で待たせる。
  void _syncSimulator() {
    final step = _step;
    _detection.setSimulatorPausedForGuide(
        step != null && step.index < TutorialStep.rideAndStop.index);
  }

  /// 「次へ」ボタンのある手順で押された。
  void next() {
    switch (_step) {
      case TutorialStep.statusIntro:
        _go(TutorialStep.rideAndStop);
      case TutorialStep.pointsEarned:
        _go(_tabs.index == AppTabController.rental
            ? TutorialStep.pressReturn
            : TutorialStep.openRentTabForReturn);
      case TutorialStep.summary:
        finish();
      default:
        break;
    }
  }

  // ---- 画面からの知らせ -------------------------------------------

  void onRentSheetOpened() {
    if (_step == TutorialStep.pickPort) _go(TutorialStep.unlock);
  }

  /// 借りずにシートを閉じたら、ポートを選ぶところに戻す。
  void onRentSheetClosed() {
    if (_step == TutorialStep.unlock && !_rental.isRiding) {
      _go(TutorialStep.pickPort);
    }
  }

  void onReturnSheetOpened() {
    if (_step == TutorialStep.pressReturn) _go(TutorialStep.pickReturnPort);
  }

  void onReturnSheetClosed() {
    if (_step == TutorialStep.pickReturnPort && _rental.isRiding) {
      _go(TutorialStep.pressReturn);
    }
  }

  // ---- 状態の変化で進める -----------------------------------------

  void _onTabs() {
    final index = _tabs.index;
    switch (_step) {
      case TutorialStep.openRentTab when index == AppTabController.rental:
        _go(TutorialStep.pickPort);
      case TutorialStep.goHome when index == AppTabController.home:
        _go(TutorialStep.statusIntro);
      case TutorialStep.openRentTabForReturn when index == AppTabController.rental:
        _go(TutorialStep.pressReturn);
      default:
        break;
    }
  }

  void _onRental() {
    final riding = _rental.isRiding;
    if (riding == _wasRiding) return;
    _wasRiding = riding;
    if (_step == null) return;

    if (riding) {
      // 借りた直後は「借りる」タブにいる。ホームへ戻るよう案内する。
      _go(_tabs.index == AppTabController.home
          ? TutorialStep.statusIntro
          : TutorialStep.goHome);
    } else {
      // どの手順の途中でも、返したら返却レポートの説明で締める。
      _go(TutorialStep.summary);
    }
  }

  void _onDetection() {
    if (_step != TutorialStep.statusIntro && _step != TutorialStep.rideAndStop) {
      return;
    }
    final award = _detection.lastAward;
    if (award != null && !identical(award, _awardBaseline)) {
      _awardBaseline = award;
      _awardPending = true;
    }
    // 獲得の演出が終わってから説明する。演出の上に重ねると見えない。
    if (_awardPending && !_detection.isCelebratingAward) {
      _awardPending = false;
      _go(TutorialStep.pointsEarned);
    }
  }

  void _go(TutorialStep step) {
    if (_step == step) return;
    _step = step;
    _syncSimulator();
    notifyListeners();
  }

  // ---- 表示内容 ---------------------------------------------------

  TutorialStepSpec? get spec {
    final step = _step;
    if (step == null) return null;
    final isGps = _detection.sourceKind == LocationSourceKind.gps;

    return switch (step) {
      TutorialStep.openRentTab => TutorialStepSpec(
          title: 'まずは自転車を借りよう',
          body: '下の「借りる」をタップしてください。',
          target: TutorialTargets.rentTab,
        ),
      TutorialStep.pickPort => TutorialStepSpec(
          title: '目の前のポートを選ぶ',
          body: 'いちばん近いポートの「借りる」をタップします。'
              'ここに出ているポートは、体験用の見本です。',
          target: TutorialTargets.firstPort,
        ),
      TutorialStep.unlock => TutorialStepSpec(
          title: 'ロックを解除する',
          body: '本物の自転車とはつながっていないので、'
              'このボタンを押すだけで借りられます。',
          target: TutorialTargets.unlockButton,
        ),
      TutorialStep.goHome => TutorialStepSpec(
          title: '地図に戻ろう',
          body: '「ホーム」をタップすると、走っている様子を地図で見られます。',
          target: TutorialTargets.homeTab,
        ),
      TutorialStep.statusIntro => TutorialStepSpec(
          title: 'ここに今の状態が出ます',
          body: '一時停止の標識に近づくと、色が変わって知らせます。'
              '標識の手前で3秒止まると、10ポイントもらえます。',
          target: TutorialTargets.statusCard,
          nextLabel: '次へ',
        ),
      TutorialStep.rideAndStop => isGps
          ? const TutorialStepSpec(
              title: 'では、走ってみましょう',
              body: '一時停止の標識の手前で、足をついて3秒止まってください。'
                  '走っている間は画面を見ず、安全を第一に。',
              dim: false,
            )
          : const TutorialStepSpec(
              title: 'デモの自転車が走り出しました',
              body: '標識の手前で自動的に止まります。そのまま地図を見ていてください。',
              dim: false,
            ),
      TutorialStep.pointsEarned => TutorialStepSpec(
          title: 'ポイントがたまりました',
          body: 'たまったポイントは、自転車を返すときに料金から割り引かれます。',
          target: TutorialTargets.statusCard,
          nextLabel: '次へ',
        ),
      TutorialStep.openRentTabForReturn => TutorialStepSpec(
          title: '自転車を返そう',
          body: '「借りる」をタップしてください。',
          target: TutorialTargets.rentTab,
        ),
      TutorialStep.pressReturn => TutorialStepSpec(
          title: '返却する',
          body: '「返却する」をタップします。'
              'ここまでの割引の見込みも、この画面で確かめられます。',
          target: TutorialTargets.returnButton,
        ),
      TutorialStep.pickReturnPort => TutorialStepSpec(
          title: '返すポートを選ぶ',
          body: 'どれを選んでも大丈夫です(体験用の見本です)。',
          target: TutorialTargets.firstReturnPort,
        ),
      TutorialStep.summary => TutorialStepSpec(
          title: '返すと、止まった分だけ安くなります',
          body: '止まれた数と割引の金額がここに出ます。これで体験はおしまいです。'
              'チュートリアルは、設定からいつでももう一度見られます。',
          target: TutorialTargets.summaryCard,
          nextLabel: 'はじめる',
        ),
    };
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabs);
    _rental.removeListener(_onRental);
    _detection.removeListener(_onDetection);
    super.dispose();
  }
}
