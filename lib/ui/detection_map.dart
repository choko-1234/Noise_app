import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/app_colors.dart';
import '../config/detection_config.dart';
import '../logic/geo.dart';
import '../models/detection_state.dart';
import '../models/rider_fix.dart';
import '../models/stop_sign.dart';
import '../state/detection_controller.dart';

/// 地図表示。周辺の標識、現在地、アクティブなコーンを描く。
class DetectionMap extends StatefulWidget {
  const DetectionMap({super.key, required this.controller});

  final DetectionController controller;

  @override
  State<DetectionMap> createState() => _DetectionMapState();
}

class _DetectionMapState extends State<DetectionMap> {
  final MapController _mapController = MapController();
  bool _hasCentered = false;

  /// 現在地に追従するか。ユーザーが地図を操作したら解除し、
  /// 「現在地に戻る」ボタンで再開する。
  /// これがないと、位置更新のたびに地図が中央へ引き戻されて手動で動かせない。
  bool _followMe = true;

  void _recenter() {
    final fix = widget.controller.lastFix;
    setState(() => _followMe = true);
    if (fix != null) {
      _mapController.move(LatLng(fix.lat, fix.lon), _mapController.camera.zoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final fix = controller.lastFix;

    if (fix != null && _followMe) {
      final target = LatLng(fix.lat, fix.lon);
      // 地図が組み上がってから動かす。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_followMe) return;
        _mapController.move(target, _hasCentered ? _mapController.camera.zoom : 18.0);
        _hasCentered = true;
      });
    }

    final markerSigns = _signsWithin(controller, _markerRadiusMeters);
    final coneSigns = _signsWithin(controller, _coneDrawRadiusMeters);

    return Stack(
      children: [
        _buildMap(controller, fix, markerSigns, coneSigns),
        if (!_followMe)
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 0, 24),
              child: FloatingActionButton.small(
                heroTag: 'recenter',
                onPressed: _recenter,
                tooltip: '現在地に戻る',
                child: const Icon(Icons.my_location),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMap(
    DetectionController controller,
    RiderFix? fix,
    List<StopSign> markerSigns,
    List<StopSign> coneSigns,
  ) {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: fix != null
            ? LatLng(fix.lat, fix.lon)
            : const LatLng(33.5832446445531, 130.401724901588),
        initialZoom: 18.0,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
        ),
        // 手で動かしたら追従をやめる。プログラムからの move は hasGesture=false。
        onPositionChanged: (_, hasGesture) {
          if (hasGesture && _followMe) {
            setState(() => _followMe = false);
          }
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.stop_manner',
          // タイルが読めない会場でも、地図以外は動き続ける。
          errorTileCallback: (_, _, _) {},
        ),
        PolygonLayer(polygons: [
          for (final sign in coneSigns) _conePolygon(sign, controller),
        ]),
        MarkerLayer(markers: [
          for (final sign in markerSigns) _signMarker(sign, controller),
          if (fix != null)
            Marker(
              point: LatLng(fix.lat, fix.lon),
              width: 26,
              height: 26,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.info,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ),
        ]),
      ],
    );
  }

  /// 標識マーカーを描く範囲。実地で「次はどこに行くか」を決められる距離。
  static const double _markerRadiusMeters = 800.0;

  /// 検知コーンの扇形を描く範囲。
  /// マーカーと同じ範囲まで描くと、扇形が数百枚になって描画が重くなる。
  static const double _coneDrawRadiusMeters = 150.0;

  /// 画面に描く標識を絞る。全 6,926 件を描くと重い。
  List<StopSign> _signsWithin(DetectionController controller, double radius) {
    final fix = controller.lastFix;
    final repo = controller.repository;
    if (fix == null || repo == null) return const [];

    return repo
        .withinRadius(fix.lat, fix.lon, radius)
        .where((s) => haversineMeters(fix.lat, fix.lon, s.lat, s.lon) <= radius)
        .toList();
  }

  /// 検知コーンを扇形として描く。方向ベクトルの向き(上流)に開く。
  Polygon _conePolygon(StopSign sign, DetectionController controller) {
    // 逆走中は強調しない。マーカーのグレーアウトと揃える。
    final isActive =
        controller.activeCone?.sign.id == sign.id && controller.coneEngaged;

    const steps = 12;
    final start = sign.dirBearingDeg - DetectionConfig.coneHalfAngleDeg;
    final sweep = DetectionConfig.coneHalfAngleDeg * 2;

    final points = <LatLng>[LatLng(sign.lat, sign.lon)];
    for (var i = 0; i <= steps; i++) {
      final bearing = start + sweep * (i / steps);
      final p = offsetLatLng(
          sign.lat, sign.lon, bearing, DetectionConfig.coneRadiusMeters);
      points.add(LatLng(p.lat, p.lon));
    }

    final color = isActive ? AppColors.approaching : AppColors.textMuted;
    return Polygon(
      points: points,
      color: color.withValues(alpha: isActive ? 0.30 : 0.10),
      borderColor: color.withValues(alpha: isActive ? 0.9 : 0.35),
      borderStrokeWidth: isActive ? 2.5 : 1.0,
    );
  }

  Marker _signMarker(StopSign sign, DetectionController controller) {
    final isInCone = controller.activeCone?.sign.id == sign.id;
    // 逆走でコーンに入っただけの標識は判定対象外。
    final isActive = isInCone && controller.coneEngaged;
    final isAwarded = controller.pointStore.history.any((a) => a.signId == sign.id);
    final isSuccess =
        isActive && controller.uiState == DetectionUiState.success;

    final state = isSuccess || isAwarded
        ? _SignMarkerState.awarded
        : isActive
            ? _SignMarkerState.active
            : isInCone
                ? _SignMarkerState.ignored
                : _SignMarkerState.idle;

    // グローとバッジのぶんだけ標識より広く取る。ぴったりにすると、
    // Clip.none でも親のレイアウト次第では端が欠ける。
    final box = _SignMarkerIcon.widthFor(state) + 12;

    return Marker(
      point: LatLng(sign.lat, sign.lon),
      width: box,
      height: box,
      child: _SignMarkerIcon(state: state),
    );
  }
}

enum _SignMarkerState {
  /// 未訪問。
  idle,

  /// コーン内かつ正走。いま判定している標識。
  active,

  /// コーン内だが逆走。判定対象外。
  ignored,

  /// ポイント獲得済み。
  awarded,
}

/// 地図上の標識マーカー。実物の「止まれ」標識をそのまま出す。
///
/// 塗りを状態色に変えると標識に見えなくなるので、色はいじらず
/// **大きさ・彩度・バッジ**で状態を分ける。この寸法では「止まれ / STOP」の
/// 字はつぶれるが、赤い逆三角形と白フチだけで標識だと読み取れる。
class _SignMarkerIcon extends StatelessWidget {
  const _SignMarkerIcon({required this.state});

  final _SignMarkerState state;

  /// 標識の横幅。判定中だけ大きく描く。
  /// 地図が標識だらけでも「いまここ」が分かるようにする。
  static const double _idleWidth = 38.0;
  static const double _activeWidth = 54.0;

  static double widthFor(_SignMarkerState state) =>
      state == _SignMarkerState.active ? _activeWidth : _idleWidth;

  /// 元画像 256x227 の縦横比。正方形に押し込むと標識が歪む。
  static const double _aspect = 227 / 256;

  /// 彩度を落とす行列。輝度は保つので、形は潰れずに色だけ抜ける。
  static const List<double> _grayscale = <double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ];

  @override
  Widget build(BuildContext context) {
    final width = widthFor(state);
    final height = width * _aspect;

    // 元画像は 256px。マーカー実寸の数倍にしかならないので、
    // デコード幅を絞ってキャッシュを1枚に抑える。
    Widget sign = Image.asset(
      'assets/images/stop_sign.png',
      width: width,
      height: height,
      cacheWidth: 192,
      filterQuality: FilterQuality.medium,
    );

    if (state == _SignMarkerState.ignored) {
      // 別の色に塗り替えず、実物から色だけ抜く。
      // 「同じ標識だが、いまは対象外」と読ませたい。
      sign = Opacity(
        opacity: 0.6,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix(_grayscale),
          child: sign,
        ),
      );
    }

    // グローとバッジは標識の外周に付けたいので、Stack は
    // マーカー枠ではなく標識の実寸に合わせる。枠に合わせると、
    // 余白のぶんだけバッジが標識から浮いて見える。
    return Center(
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (state == _SignMarkerState.active)
              // 標識そのものは実物の赤のままなので、強調はうしろの光でつける。
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.signActive.withValues(alpha: 0.55),
                        blurRadius: 18,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
            Positioned.fill(child: sign),
            if (state == _SignMarkerState.awarded)
              Positioned(
                right: -3,
                top: -3,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.signAwarded,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.check, size: 10, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
