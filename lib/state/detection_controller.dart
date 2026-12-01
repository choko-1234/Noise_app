import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../config/detection_config.dart';
import '../data/point_store.dart';
import '../data/sign_repository.dart';
import '../location/gps_location_source.dart';
import '../location/location_source.dart';
import '../location/simulated_location_source.dart';
import '../logic/approach_tracker.dart';
import '../logic/cone_detector.dart';
import '../logic/cone_tracker.dart';
import '../logic/geo.dart';
import '../logic/stop_judge.dart';
import '../models/detection_state.dart';
import '../models/rental.dart';
import '../models/rider_fix.dart';
import '../models/stop_sign.dart';
import '../sensors/feedback_player.dart';
import '../sensors/motion_monitor.dart';

enum LocationSourceKind { gps, simulator }

/// 位置・センサー・判定・ポイントを結線する中心。
///
/// UI はこの ChangeNotifier だけを購読すればよい。
class DetectionController extends ChangeNotifier {
  DetectionController({
    SignRepository? repository,
    PointStore? pointStore,
    LocationSourceKind initialSource = LocationSourceKind.simulator,
  })  : pointStore = pointStore ?? PointStore(),
        _sourceKind = initialSource {
    _repository = repository;
    // 自転車を借りるまでは、シミュレータを出発地点で待たせる。
    _simSource.hold();
  }

  SignRepository? _repository;
  final PointStore pointStore;

  final StopJudge _judge = StopJudge();
  final ConeTracker _coneTracker = ConeTracker();
  final ApproachTracker _approach = ApproachTracker();
  final MotionMonitor _motion = MotionMonitor();

  /// 自前の振動で加速度が乱れるので、鳴らしたらサンプルを捨てさせる。
  late final FeedbackPlayer _feedback =
      FeedbackPlayer(onVibrate: _motion.discardSamples);

  final GpsLocationSource _gpsSource = GpsLocationSource();
  final SimulatedLocationSource _simSource = SimulatedLocationSource();

  StreamSubscription<RiderFix>? _fixSubscription;
  Timer? _ticker;

  final StreamController<PassEvent> _passEvents =
      StreamController<PassEvent>.broadcast();

  /// 標識を1回通り過ぎるたびに、止まれたかどうかを流す。
  ///
  /// レンタル中の「止まれた数 / 近づいた数」を数えるのに使う。
  /// 正しい向きで近づいた訪問だけを流す(逆走は流さない)。
  Stream<PassEvent> get passEvents => _passEvents.stream;

  // ---- 公開状態 -------------------------------------------------

  bool get isReady => _repository != null;
  SignRepository? get repository => _repository;

  LocationSourceKind _sourceKind;
  LocationSourceKind get sourceKind => _sourceKind;

  /// 自転車に乗っている間か。シミュレータはこの間だけルートを走る。
  bool _rideActive = false;
  bool get rideActive => _rideActive;

  SimulatedLocationSource get simulator => _simSource;

  RiderFix? _lastFix;
  RiderFix? get lastFix => _lastFix;

  ConeHit? _activeCone;
  ConeHit? get activeCone => _activeCone;

  /// コーン内にいて、かつ標識へ近づいてきたか。
  ///
  /// false のまま滞在しているのは逆走(標識を通過してから領域に入った)。
  /// 振動も音も出さず、地図上ではグレーアウトする。
  bool _coneEngaged = false;
  bool get coneEngaged => _coneEngaged;

  /// 当初仕様どおりの解釈で判定した場合の結果。デバッグ表示専用。
  ConeHit? _specCone;
  ConeHit? get specCone => _specCone;

  DetectionUiState _uiState = DetectionUiState.waiting;
  DetectionUiState get uiState => _uiState;

  double _stopProgress = 0.0;
  double get stopProgress => _stopProgress;

  Duration _stopRemaining = DetectionConfig.stopHoldDuration;
  Duration get stopRemaining => _stopRemaining;

  double? _accelVariance;
  double? get accelVariance => _accelVariance;
  int get accelSampleCount => _motion.sampleCount;
  bool get accelAvailable => _motion.isAvailable;

  PointAward? _lastAward;
  PointAward? get lastAward => _lastAward;

  /// 停止に成功したのにポイントが入らなかったときの、クールダウンの残り。
  ///
  /// 該当しなければ null。「成功と言われたのにポイントが増えない」状態の
  /// 理由を画面に出すために使う。
  Duration? get awardCooldownRemaining {
    if (!_succeededThisVisit || _awardedThisVisit) return null;

    final signId = _visitedSignId;
    if (signId == null) return null;

    final last = _lastAwardedAt[signId];
    if (last == null) return null;

    final left = DetectionConfig.signCooldown - DateTime.now().difference(last);
    return left.isNegative ? null : left;
  }

  /// 獲得演出を出してよい期間か。
  ///
  /// uiState が success でも、クールダウン中の再訪ではポイントが入っていない。
  /// uiState だけで出すと、前回の獲得内容がそのまま再表示されてしまう。
  bool get isCelebratingAward {
    final until = _successUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  StopSign? _lastAwardSign;
  StopSign? get lastAwardSign => _lastAwardSign;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  /// 地図タイルが読めない会場向けのフォールバック表示。
  bool _mapEnabled = true;
  bool get mapEnabled => _mapEnabled;

  // ---- 内部状態 -------------------------------------------------

  final Map<int, DateTime> _lastAwardedAt = {};
  int? _visitedSignId;
  StopSign? _visitedSign;

  /// この訪問で一度でも正しい向きで近づいたか。
  ///
  /// _coneEngaged は毎tick計算し直すので、訪問の終わりには使えない。
  bool _visitEverEngaged = false;

  /// この訪問の結果を passEvents に流し済みか。
  /// デバッグの「停止成功を再現」で先に流したとき、出口で二重に流さないため。
  bool _visitReported = false;
  bool _awardedThisVisit = false;

  /// この訪問で停止に成功したか。
  ///
  /// ★ ポイント付与(_awardedThisVisit)とは別に持つ。
  ///   クールダウン中の再訪では停止に成功してもポイントは入らないので、
  ///   付与を基準にすると音が鳴らず、振動も止まらなくなる。
  bool _succeededThisVisit = false;

  DateTime? _successUntil;

  // ---------------------------------------------------------------

  Future<void> initialize() async {
    _repository ??= await SignRepository.loadFromAssets([
      'assets/stop_signs_nishiku.csv',
      // 発表デモ用に手で足した標識。元データとは分けて管理する。
      'assets/stop_signs_demo.csv',
    ]);
    _motion.start();
    await _feedback.initialize();

    // ★ 画面が消えると iOS はアプリを止める。
    //   ポケットに入れたまま走る想定なので、自動ロックを抑止する。
    //   バックグラウンド位置情報は未対応(gps_location_source.dart 参照)。
    try {
      await WakelockPlus.enable();
    } catch (error) {
      debugPrint('画面の自動ロックを抑止できませんでした: $error');
    }

    _ticker = Timer.periodic(DetectionConfig.uiTickInterval, (_) => _evaluate());
    await _attachSource();
    notifyListeners();
  }

  // ---- フィードバック設定 ---------------------------------------

  bool get soundEnabled => _feedback.soundEnabled;
  set soundEnabled(bool value) {
    _feedback.soundEnabled = value;
    notifyListeners();
  }

  /// ブラウザ版: 画面がタップされるたびに呼ぶ。最初の1回で効果音を鳴らせるようになる。
  void unlockFeedback() => _feedback.unlockForWeb();

  bool get vibrationEnabled => _feedback.vibrationEnabled;
  set vibrationEnabled(bool value) {
    _feedback.vibrationEnabled = value;
    if (!value) _feedback.stopConePulse();
    notifyListeners();
  }

  LocationSource get _currentSource =>
      _sourceKind == LocationSourceKind.gps ? _gpsSource : _simSource;

  Future<void> _attachSource() async {
    await _fixSubscription?.cancel();
    _fixSubscription = _currentSource.fixes.listen(_onFix);

    try {
      _errorMessage = null;
      await _currentSource.start();
    } catch (error) {
      _errorMessage = error is StateError ? error.message : '$error';
    }
    notifyListeners();
  }

  Future<void> setSource(LocationSourceKind kind) async {
    if (_sourceKind == kind) return;
    await _currentSource.stop();

    _sourceKind = kind;
    _lastFix = null;
    _activeCone = null;
    _specCone = null;
    _coneEngaged = false;
    _judge.reset();
    _coneTracker.reset();
    _resetVisit();
    _feedback.stopConePulse();
    _uiState = DetectionUiState.waiting;

    await _attachSource();
  }

  /// 借りたら走り出し、返したら出発地点に戻って待つ(シミュレータのみ)。
  ///
  /// 実GPSでは何もしない。位置は本人が動かすため。
  Future<void> setRideActive(bool active) async {
    if (_rideActive == active) return;
    _rideActive = active;
    await _applySimulatorMotion();
    notifyListeners();
  }

  /// チュートリアルの説明を読んでいる間は、借りていても走り出さない。
  ///
  /// 説明の裏で標識に着いてしまうと、いちばん見せたい場面を見逃すため。
  bool _simPausedForGuide = false;

  Future<void> setSimulatorPausedForGuide(bool paused) async {
    if (_simPausedForGuide == paused) return;
    _simPausedForGuide = paused;
    await _applySimulatorMotion();
    notifyListeners();
  }

  Future<void> _applySimulatorMotion() => _rideActive && !_simPausedForGuide
      ? _simSource.play()
      : _simSource.hold();

  void toggleMap() {
    _mapEnabled = !_mapEnabled;
    notifyListeners();
  }

  // ---------------------------------------------------------------

  void _onFix(RiderFix fix) {
    // 精度が粗すぎる fix は捨てる。都市部では大きく飛ぶことがある。
    final accuracy = fix.accuracyMeters;
    if (accuracy != null && accuracy > DetectionConfig.maxAcceptableAccuracyMeters) {
      return;
    }

    _lastFix = fix;
    _evaluate();
  }

  void _evaluate() {
    final repo = _repository;
    final fix = _lastFix;
    final now = DateTime.now();

    _accelVariance = _motion.variance;

    if (repo == null || fix == null) {
      _setUiState(DetectionUiState.waiting);
      return;
    }

    // 位置更新が途絶えている間は判定を進めない(古い fix での誤検知を防ぐ)。
    final fixAge = now.difference(fix.timestamp);
    final fixIsFresh = fixAge <= DetectionConfig.maxFixAgeForJudging;

    final candidates = repo.near(fix.lat, fix.lon);
    // 出入りはヒステリシス付きで追う。生の判定を直接使うと
    // 境界付近の GPS の揺れで 3秒カウントがリセットされ続ける。
    _activeCone = _coneTracker.update(fix.lat, fix.lon, candidates, now);
    _specCone =
        findActiveCone(fix.lat, fix.lon, candidates, upstreamVector: false);

    final cone = _activeCone;

    if (cone == null) {
      _judge.reset();
      _closeVisit(now);
      _resetVisit();
      _feedback.stopConePulse();
      _coneEngaged = false;
      _stopProgress = 0.0;
      _stopRemaining = DetectionConfig.stopHoldDuration;
      _setUiState(_resolveIdleState(now));
      return;
    }

    // 別の標識のコーンに入り直したら、判定をやり直す。
    if (_visitedSignId != cone.sign.id) {
      _closeVisit(now);
      _visitedSignId = cone.sign.id;
      _visitedSign = cone.sign;
      _visitEverEngaged = false;
      _visitReported = false;
      _awardedThisVisit = false;
      _succeededThisVisit = false;
      _approach.reset();
      _judge.reset();
    }

    // 逆走の除外。標識へ近づいた形跡がなければ、この訪問は無効。
    _coneEngaged = _approach.update(cone.distanceMeters);
    if (_coneEngaged) _visitEverEngaged = true;

    if (!_coneEngaged) {
      // 何も鳴らさない。地図では標識をグレーアウトして「対象外」を示す。
      _judge.reset();
      _feedback.stopConePulse();
      _stopProgress = 0.0;
      _stopRemaining = DetectionConfig.stopHoldDuration;
      _setUiState(_resolveIdleState(now));
      return;
    }

    final phase = fixIsFresh
        ? _judge.update(
            speedMps: fix.speedMps,
            accelVariance: _accelVariance,
            now: now,
          )
        : StopPhase.notStopped;

    if (!fixIsFresh) _judge.reset();

    _stopProgress = _judge.progressAt(now);
    _stopRemaining = _judge.remainingAt(now);

    // 停止成功の瞬間に1回だけ鳴らす。判定は 100ms ごとに回るので、
    // phase を直接見ると成功している間ずっと鳴り続ける。
    if (phase == StopPhase.succeeded && !_succeededThisVisit) {
      _succeededThisVisit = true;
      _feedback.playSuccess(); // 振動のパルス停止もここで行う

      if (_canAward(cone.sign.id, now)) {
        _award(cone.sign, fix, now);
      }
    }

    // コーン内にいて、まだ止まれていない間だけ振動を続ける。
    // 訪問リセットより後に置くこと。先に見ると、隣の標識へ移った直後の
    // 1tick だけ前の標識のフラグを見てしまう。
    if (!_succeededThisVisit) {
      _feedback.startConePulse();
    }

    _setUiState(switch (phase) {
      StopPhase.succeeded => DetectionUiState.success,
      StopPhase.holding => DetectionUiState.stopping,
      StopPhase.notStopped => _successUntil != null && now.isBefore(_successUntil!)
          ? DetectionUiState.success
          : DetectionUiState.approaching,
    });
  }

  DetectionUiState _resolveIdleState(DateTime now) {
    if (_successUntil != null && now.isBefore(_successUntil!)) {
      return DetectionUiState.success;
    }
    return DetectionUiState.scanning;
  }

  bool _canAward(int signId, DateTime now) {
    // 1段目: 同じコーンに滞在している間は1回だけ。
    if (_awardedThisVisit) return false;

    // 2段目: コーンを出入りしても、クールダウン中は付与しない。
    final last = _lastAwardedAt[signId];
    if (last != null && now.difference(last) < DetectionConfig.signCooldown) {
      return false;
    }
    return true;
  }

  void _award(StopSign sign, RiderFix fix, DateTime now) {
    final award = PointAward(
      signId: sign.id,
      points: DetectionConfig.pointsPerStop,
      at: now,
      lat: fix.lat,
      lon: fix.lon,
    );

    pointStore.add(award);
    _lastAwardedAt[sign.id] = now;
    _awardedThisVisit = true;
    _lastAward = award;
    _lastAwardSign = sign;
    _successUntil = now.add(DetectionConfig.successOverlayDuration);
  }

  /// 訪問の終わりに、止まれたかどうかを確定して流す。
  void _closeVisit(DateTime now) {
    final sign = _visitedSign;
    if (sign == null || !_visitEverEngaged || _visitReported) return;
    _visitReported = true;
    _passEvents.add(PassEvent(sign: sign, at: now, stopped: _succeededThisVisit));
  }

  void _resetVisit() {
    _visitedSignId = null;
    _visitedSign = null;
    _visitEverEngaged = false;
    _visitReported = false;
    _awardedThisVisit = false;
    _succeededThisVisit = false;
    _approach.reset();
  }

  Object? _lastSignature;

  void _setUiState(DetectionUiState state) {
    _uiState = state;

    // 判定は 100ms ごとに回るが、毎回通知すると地図が無駄に再描画される。
    // 表示に効く値が動いたときだけ通知する。
    final signature = Object.hash(
      state,
      _activeCone?.sign.id,
      (_stopProgress * 50).round(), // 2% 刻み
      _lastFix?.timestamp,
      _lastAward?.at,
      _errorMessage,
    );
    if (signature == _lastSignature) return;
    _lastSignature = signature;
    notifyListeners();
  }

  // ---- デモ用の手動トリガ ---------------------------------------

  /// 現在地から最も近い標識を返す(角度は無視)。デバッグ表示と手動トリガ用。
  ({StopSign sign, double distance, double angleError})? nearestSign() {
    final repo = _repository;
    final fix = _lastFix;
    if (repo == null || fix == null) return null;

    StopSign? best;
    var bestDistance = double.infinity;
    for (final sign in repo.near(fix.lat, fix.lon)) {
      final d = haversineMeters(fix.lat, fix.lon, sign.lat, sign.lon);
      if (d < bestDistance) {
        bestDistance = d;
        best = sign;
      }
    }
    if (best == null) return null;

    final observed = bearingDeg(best.lat, best.lon, fix.lat, fix.lon);
    return (
      sign: best,
      distance: bestDistance,
      angleError: angleDiffDeg(observed, best.dirBearingDeg),
    );
  }

  /// GPS が不調でも演出まで見せられるようにする保険。
  void debugForceSuccess() {
    final fix = _lastFix;
    final sign = _activeCone?.sign ?? nearestSign()?.sign;
    if (fix == null || sign == null) return;

    final now = DateTime.now();
    _lastAwardedAt.remove(sign.id);
    _awardedThisVisit = false;
    _succeededThisVisit = true;
    _award(sign, fix, now);
    _feedback.playSuccess();
    _uiState = DetectionUiState.success;

    // コーンの外で押すと訪問の終わりが来ないので、ここで流す。
    // 判定中の標識なら、出口で二重に流さないよう流し済みにしておく。
    if (_visitedSign?.id == sign.id) _visitReported = true;
    _passEvents.add(PassEvent(sign: sign, at: now, stopped: true));
    notifyListeners();
  }

  /// ポイントを使う(レンタサイクルの割引など)。残高の表示も更新させる。
  void spendPoints(PointSpend spend) {
    pointStore.spend(spend);
    notifyListeners();
  }

  /// 止まらずに通り過ぎた1件を流す。
  ///
  /// デモ用の標識は2本しかなく、シミュレータでは「止まれなかった」が起きない。
  /// 返却画面の「もらい損ね」を見せるための保険。
  void debugRecordMiss() {
    final sign = _activeCone?.sign ?? nearestSign()?.sign;
    if (sign == null) return;
    _passEvents.add(PassEvent(sign: sign, at: DateTime.now(), stopped: false));
  }

  /// テスト用。位置の供給元を通さずに fix を1件流す。
  @visibleForTesting
  void debugFeedFix(RiderFix fix) => _onFix(fix);

  /// クールダウンと獲得履歴を消して、同じ標識で何度でもデモできるようにする。
  void debugResetAwards() {
    _lastAwardedAt.clear();
    _resetVisit();
    _judge.reset();
    _lastAward = null;
    _lastAwardSign = null;
    _successUntil = null;
    pointStore.reset();
    notifyListeners();
  }

  /// 初めて開いた状態に戻す(ログアウト用)。
  ///
  /// ポイントと獲得の記録を消し、デモ(シミュレータ)を出発地点で待たせ、
  /// 地図・効果音・振動も既定に戻す。
  Future<void> resetForNewUser() async {
    debugResetAwards();
    _mapEnabled = true;
    _feedback.soundEnabled = true;
    _feedback.vibrationEnabled = true;
    await setSimulatorPausedForGuide(false);
    await setRideActive(false);
    await setSource(LocationSourceKind.simulator);
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _fixSubscription?.cancel();
    _gpsSource.dispose();
    _simSource.dispose();
    _motion.dispose();
    _feedback.dispose();
    _passEvents.close();
    WakelockPlus.disable().catchError((Object _) {});
    super.dispose();
  }
}
