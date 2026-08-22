import 'package:flutter/services.dart' show rootBundle;

import '../models/stop_sign.dart';

/// 標識データの保持と近傍検索。
///
/// 位置更新のたびに全件ループしても西区 6,926 件なら間に合うが、
/// 後日渡される県全体のデータは 60,215 件になるため、
/// 緯度経度を 1/1000 度(約 111m × 93m)に丸めた粗いグリッドで索引する。
class SignRepository {
  SignRepository._(this.signs, this._grid);

  final List<StopSign> signs;
  final Map<(int, int), List<StopSign>> _grid;

  static const double _cellDeg = 0.001;

  /// アセットの CSV を読み込む。
  /// 列は `latitude,longitude,direction_latitude,direction_longitude`。
  static Future<SignRepository> loadFromAsset(String assetPath) =>
      loadFromAssets([assetPath]);

  /// 複数の CSV を合流させて読み込む。
  ///
  /// 元データ(県警の規制情報)に手を入れずに、デモ用の標識を
  /// 別ファイルで足せるようにするためのもの。
  static Future<SignRepository> loadFromAssets(List<String> assetPaths) async {
    final sources = <String>[];
    for (final path in assetPaths) {
      sources.add(await rootBundle.loadString(path));
    }
    return parseCsvAll(sources);
  }

  /// テストから直接呼べるように、文字列パースを分けてある。
  static SignRepository parseCsv(String raw) => parseCsvAll([raw]);

  static SignRepository parseCsvAll(List<String> sources) {
    final signs = <StopSign>[];

    for (final raw in sources) {
      final lines = raw.split('\n');

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.isEmpty) continue;
        if (i == 0 && line.startsWith('latitude')) continue; // ヘッダ

        final parts = line.split(',');
        if (parts.length < 4) continue;

        final lat = double.tryParse(parts[0]);
        final lon = double.tryParse(parts[1]);
        final dirLat = double.tryParse(parts[2]);
        final dirLon = double.tryParse(parts[3]);
        if (lat == null || lon == null || dirLat == null || dirLon == null) {
          continue;
        }

        // id は全ソース通しの連番。ポイントのクールダウン管理に使うので
        // ファイルをまたいで重複させない。
        signs.add(StopSign(
          id: signs.length,
          lat: lat,
          lon: lon,
          dirLat: dirLat,
          dirLon: dirLon,
        ));
      }
    }

    final grid = <(int, int), List<StopSign>>{};
    for (final sign in signs) {
      grid.putIfAbsent(_cellOf(sign.lat, sign.lon), () => <StopSign>[]).add(sign);
    }
    return SignRepository._(signs, grid);
  }

  static (int, int) _cellOf(double lat, double lon) =>
      ((lat / _cellDeg).floor(), (lon / _cellDeg).floor());

  /// 現在地の周囲 3×3 セル(約 330m 四方)の標識を返す。
  /// 検知半径 15m に対して十分な余裕がある。
  List<StopSign> near(double lat, double lon) => _cells(lat, lon, 1);

  /// 地図表示用に、[radiusMeters] を覆う範囲の標識を返す。
  ///
  /// 検知には [near] を使うこと。こちらはセル単位の粗い絞り込みなので、
  /// 呼び出し側で実距離のフィルタをかける前提。
  List<StopSign> withinRadius(double lat, double lon, double radiusMeters) {
    // 経度 0.001° は北緯 33° で約 93m。緯度方向(約 111m)より狭いので、
    // こちらを基準にすればどちらの向きも取りこぼさない。
    final span = (radiusMeters / 93.0).ceil();
    return _cells(lat, lon, span);
  }

  List<StopSign> _cells(double lat, double lon, int span) {
    final (cy, cx) = _cellOf(lat, lon);
    final result = <StopSign>[];
    for (var dy = -span; dy <= span; dy++) {
      for (var dx = -span; dx <= span; dx++) {
        final bucket = _grid[(cy + dy, cx + dx)];
        if (bucket != null) result.addAll(bucket);
      }
    }
    return result;
  }
}
