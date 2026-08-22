# 一時停止マナー向上アプリ — プロトタイプ

自転車の一時停止マナーを向上させるアプリのプロトタイプ。
一時停止標識への接近をリアルタイムに検知し、実際に止まったらポイントを付与する。

## すぐ動かす

```bash
flutter pub get
flutter test          # 42件
flutter run -d chrome # または -d macos / -d <iPhone>
```

起動直後は**シミュレータ再生**が既定。実機を走らせなくても
「接近 → 減速 → 3秒停止 → 加点演出」が約16秒で一通り流れる。
右下の ⚙ ボタンでデバッグパネルが開き、実GPSへの切替や再生操作ができる。

## 検知ロジック

### コーン判定(標識への接近)

| 条件 | 進入 | 退出 |
|---|---|---|
| 距離 | 標識から 15m 以内 | 20m 超で退出 |
| 方向 | 角度差 ±35° 以内 | ±50° 超で退出 |

進入と退出でしきい値を変えている(ヒステリシス)。同じ値にすると、境界付近で
GPS の揺れにより「中/外」が高速で反転し、**3秒カウントが永久に成立しない**。
緩い判定からも外れたあと、さらに 3秒 の猶予を置いてから退出とみなす。
実装は `lib/logic/cone_tracker.dart`。

**方向ベクトルの向きに注意。** CSV の方向座標は元データの
「進入方向(座標)」列で、標識から見て **進行方向とは逆(上流 = ライダーが来る側)**
を指す。西区 6,926 件で検定した結果:

- 交差点クラスタ中心から外向き **92.6%** (3,422 / 3,696件)
- 「標識→クラスタ中心」との角度差 中央値 **172.9°**(ほぼ真逆)
- オフセットは全件きっかり **5.006m**、方位は **10度刻み**

そのため判定は `bearing(標識 → ユーザー)` を方向ベクトル方位と比較する。
逆に実装すると 180° ずれ、標識を通過したあとにしか反応しない。
この決定は `test/cone_detector_test.dart` でテストに固定してある。
実地で検知しない場合は、まず `DetectionConfig.coneUsesUpstreamVector` を疑うこと。
デバッグパネルには両解釈の判定結果が並べて表示される。

### 進行方向の判定(逆走の除外)

コーンは**位置の判定でしかない**ため、逆走してきたライダーも標識を通過したあと
同じ領域に入ってしまう。正走なら標識までの距離は縮み、逆走なら伸びる。
訪問中に観測した**最大距離から 3m 以上縮んだ**実績を要求してこれを弾く。
逆走と判定した標識は、振動も音も出さず地図上でグレーアウトする。
実装は `lib/logic/approach_tracker.dart`。

### 停止判定

- **主判定**: GPS が直接提供する `speed` が 0.5 m/s 以下(位置の差分からは計算しない)
- **補助判定**: 直近2秒の加速度(重力除去済み)ノルムの分散が 0.15 以下
- 上記が **3秒間継続** したら停止成功

### フィードバック

コーン滞在中は 1.2秒おきに `HapticFeedback.vibrate()`(通知と同じ強さ)。
Taptic Engine の触覚では**ポケットの中で気づけない**ため。停止成功で振動を止め、
効果音を鳴らす。画面が消えると iOS がアプリを止めるので `wakelock_plus` で自動ロックを抑止。

### ポイント

停止成功で 10pt。二重付与は2段構えで防いでいる。

1. 同じコーンに滞在している間は1回だけ(`_awardedThisVisit`)
2. コーンを出入りしても5分間はクールダウン(`signCooldown`)

## 調整するとき

しきい値はすべて **`lib/config/detection_config.dart`** に集約してある。
実地調整はこのファイルだけ触ればよい。

## 実装上の落とし穴(対処済み)

| 箇所 | 内容 |
|---|---|
| `gps_location_source.dart` | `distanceFilter: 0` 必須。0以外だと**停止中に位置更新が来ず、3秒判定が永久に成立しない** |
| 同上 | iOS は静止を検知すると更新を自動停止する。`pauseLocationUpdatesAutomatically: false` が必須 |
| `stop_judge.dart` | iOS の `CLLocation.speed` は無効時に **-1**。`speed >= 0` を課さないと走行中に誤って加点される |
| `detection_controller.dart` | 進捗表示のため 100ms ごとに判定を回すが、位置更新が5秒途絶えたら判定を止める(古い fix での誤検知防止) |
| `motion_monitor.dart` | `sensors_plus` は android/ios/web のみ対応。非対応環境では呼ぶ前に弾く(非同期例外になるため) |
| 同上 | 重力除去済みの `userAccelerometerEventStream` を使う。生の加速度だと端末の傾きが分散に混入する |
| 同上 | **自前のバイブで分散が跳ね上がり、停止が成立しなくなる**。鳴らした瞬間に `discardSamples()` でバッファを捨てる |
| `feedback_player.dart` | `AudioPlayer` はコンストラクタ内で非同期にプラグインを初期化する。実装のない環境で作ると try/catch で捕まえられない例外になるため、生成前にプラットフォームを確認する |
| `detection_controller.dart` | フィードバックは**ポイント付与ではなく停止成功**に紐づける。クールダウン中の再訪で音が鳴らず振動も止まらなくなるため |

## 構成

```
lib/
├── config/detection_config.dart   ★ 全しきい値
├── logic/     geo / cone_detector / cone_tracker(ヒステリシス)
                / approach_tracker(逆走の除外) / stop_judge
├── data/      sign_repository(CSV+グリッド索引) / point_store
├── location/  location_source(抽象) / gps / simulated
├── sensors/   motion_monitor / feedback_player(振動・効果音)
├── state/     detection_controller (ChangeNotifier)
└── ui/        home / status_card / detection_map / point_award_overlay
                / debug_panel / mock(履歴・ランキング・設定)
how-it-works.html                  発表用の解説資料(図解・単体で開ける)
```

標識データは `assets/stop_signs_nishiku.csv`(福岡市西区 6,926件)。
`lat,lon,dir_lat,dir_lon` の4列で、緯度経度を 1/1000度に丸めたグリッドで索引する。
県全体版(一時停止 60,215件)に差し替えても、そのまま動く想定。

## スコープ外

ユーザー認証、バックエンド連携、バックグラウンド動作は含まない。
履歴・ランキング・設定画面は静的なダミーデータのモック。
