import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../state/tutorial_controller.dart';

/// チュートリアルのスポットライト。
///
/// 対象のボタンだけを明るく切り抜き、それ以外を暗くして触れないようにする。
/// ボトムシートの中のボタンも照らせるよう、MaterialApp.builder で
/// Navigator ごと包んで使う(画面遷移やシートより上に重なる)。
class TutorialOverlay extends StatefulWidget {
  const TutorialOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay>
    with SingleTickerProviderStateMixin {
  /// 対象の位置を毎フレーム測り直す。シートが開くアニメーションや
  /// スクロールで対象が動いても、切り抜きが追いかけるようにする。
  late final Ticker _ticker = createTicker((_) => _remeasure());

  final GlobalKey _stackKey = GlobalKey();
  Rect? _hole;
  TutorialStepSpec? _spec;

  /// 切り抜きを対象より少し大きくする余白。
  static const _holePadding = 6.0;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _remeasure() {
    final rect = _measure(_spec?.target);
    if (rect != _hole) setState(() => _hole = rect);
  }

  Rect? _measure(GlobalKey? target) {
    final box = target?.currentContext?.findRenderObject();
    final stack = _stackKey.currentContext?.findRenderObject();
    if (box is! RenderBox || stack is! RenderBox) return null;
    if (!box.attached || !box.hasSize || !stack.hasSize) return null;

    final topLeft = box.localToGlobal(Offset.zero, ancestor: stack);
    return (topLeft & box.size).inflate(_holePadding);
  }

  void _syncTicker(bool active) {
    if (!mounted) return;
    if (active && !_ticker.isActive) {
      _ticker.start();
    } else if (!active && _ticker.isActive) {
      _ticker.stop();
      setState(() => _hole = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tutorial = context.watch<TutorialController?>();
    final spec = tutorial?.spec;
    _spec = spec;
    final needsTarget = spec?.target != null;
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _syncTicker(needsTarget),
    );

    final hole = needsTarget ? _hole : null;

    return Stack(
      key: _stackKey,
      children: [
        widget.child,
        if (tutorial != null && spec != null) ...[
          if (spec.dim && hole != null) ...[
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _SpotlightPainter(hole)),
              ),
            ),
            ..._barriersAround(hole),
          ],
          // 対象がまだ画面に出ていない(シートが開く途中など)間は案内を出さない。
          if (!needsTarget || hole != null)
            _placeCard(context, tutorial, spec, spec.dim ? hole : null),
        ],
      ],
    );
  }

  /// 切り抜きの外側だけタップを吸収する4枚の板。
  List<Widget> _barriersAround(Rect hole) {
    Widget block() => const AbsorbPointer(child: SizedBox.expand());
    return [
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: hole.top.clamp(0, double.infinity),
        child: block(),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: hole.bottom,
        bottom: 0,
        child: block(),
      ),
      Positioned(
        left: 0,
        width: hole.left.clamp(0, double.infinity),
        top: hole.top,
        height: hole.height,
        child: block(),
      ),
      Positioned(
        left: hole.right,
        right: 0,
        top: hole.top,
        height: hole.height,
        child: block(),
      ),
    ];
  }

  Widget _placeCard(
    BuildContext context,
    TutorialController tutorial,
    TutorialStepSpec spec,
    Rect? hole,
  ) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final card = _TutorialCard(tutorial: tutorial, spec: spec);

    // 暗くしない手順(走っている間)と、「次へ」で進む説明だけの手順は、
    // 下のタブバーの少し上に固定する。照らす状態カードは走るにつれて伸び縮みするので、
    // それに合わせて動かすと「次へ」ボタンが逃げて押しにくい。
    if (hole == null || spec.nextLabel != null) {
      return Positioned(
        left: 16,
        right: 16,
        bottom: media.padding.bottom + 96,
        child: card,
      );
    }

    // 対象が画面の下半分にあればカードは上に、上半分にあれば下に置く。
    if (hole.center.dy > size.height / 2) {
      return Positioned(
        left: 16,
        right: 16,
        bottom: size.height - hole.top + 14,
        child: card,
      );
    }
    return Positioned(left: 16, right: 16, top: hole.bottom + 14, child: card);
  }
}

class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter(this.hole);

  final Rect hole;

  @override
  void paint(Canvas canvas, Size size) {
    final cutout = RRect.fromRectAndRadius(hole, const Radius.circular(20));
    // ★ Path.combine(difference) は使わない。Web版(iPhone の Safari)では
    //   切り抜きが効かず、枠の中まで暗いままになった。
    //   外枠と穴を1本のパスに入れて even-odd で塗れば、どの描画方式でも穴が開く。
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(cutout);
    canvas.drawPath(
      shade,
      Paint()..color = Colors.black.withValues(alpha: 0.66),
    );
    canvas.drawRRect(
      cutout,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = AppColors.brandLight,
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.hole != hole;
}

class _TutorialCard extends StatelessWidget {
  const _TutorialCard({required this.tutorial, required this.spec});

  final TutorialController tutorial;
  final TutorialStepSpec spec;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 12,
      shadowColor: const Color(0x550F5132),
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 10, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${tutorial.stepNumber} / ${tutorial.stepCount}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brand,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => _confirmSkip(context),
                  child: const Text('スキップ'),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    spec.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    spec.body,
                    style: const TextStyle(fontSize: 14.5, height: 1.5),
                  ),
                  if (spec.nextLabel != null) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: tutorial.next,
                        child: Text(spec.nextLabel!),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// オーバーレイは Navigator より上にあり showDialog が使えないので、
  /// 確認は挟まずに終え、設定からやり直せることだけ伝える。
  void _confirmSkip(BuildContext context) {
    tutorial.finish();
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(const SnackBar(content: Text('チュートリアルは設定からもう一度見られます')));
  }
}
