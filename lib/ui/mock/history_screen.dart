import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/app_colors.dart';
import '../../data/point_store.dart';
import '../../state/detection_controller.dart';
import '../common/app_surfaces.dart';

/// 履歴の種類。上の切り替えで絞り込む。
enum _Kind { stop, rentalStart, rentalEnd, discount }

enum _Filter { all, stops, rental }

class _Entry {
  const _Entry(this.kind, this.title, this.at, [this.points]);

  final _Kind kind;
  final String title;
  final DateTime at;

  /// 増えた(+)・使った(−)ポイント。無ければ表示しない。
  final int? points;

  bool matches(_Filter filter) => switch (filter) {
        _Filter.all => true,
        _Filter.stops => kind == _Kind.stop,
        _Filter.rental => kind != _Kind.stop,
      };
}

/// 履歴。このセッションで実際に検知した分に、見栄え用のダミーデータを混ぜて表示する(モック)。
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _Filter _filter = _Filter.all;

  static final _mockEntries = <MockHistoryEntry>[
    MockHistoryEntry(
      placeName: '福岡市西区 姪浜駅南',
      points: 10,
      at: DateTime(2026, 8, 8, 16, 24),
    ),
    MockHistoryEntry(
      placeName: '福岡市西区 生の松原 3丁目',
      points: 10,
      at: DateTime(2026, 8, 8, 8, 15),
    ),
    MockHistoryEntry(
      placeName: '福岡市西区 今宿東 1丁目',
      points: 10,
      at: DateTime(2026, 8, 7, 19, 3),
    ),
  ];

  /// 見本のレンタサイクル利用。
  static final _mockRides = <_Entry>[
    _Entry(_Kind.rentalEnd, 'ライド終了', DateTime(2026, 8, 8, 17, 5), 30),
    _Entry(_Kind.rentalStart, 'レンタサイクル利用開始', DateTime(2026, 8, 8, 16, 20)),
  ];

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<DetectionController>();
    final store = controller.pointStore;
    final repo = controller.repository;

    final live = <_Entry>[
      for (final award in store.history)
        _Entry(
          _Kind.stop,
          repo == null ? '一時停止を検知' : signDisplayName(repo.signs[award.signId]),
          award.at,
          award.points,
        ),
      for (final spend in store.spends)
        _Entry(_Kind.discount, spend.reason, spend.at, -spend.points),
    ]..sort((a, b) => b.at.compareTo(a.at));

    final past = <_Entry>[
      for (final m in _mockEntries) _Entry(_Kind.stop, m.placeName, m.at, m.points),
      ..._mockRides,
    ]..sort((a, b) => b.at.compareTo(a.at));

    final stopCount = _mockEntries.length + store.sessionStopCount;
    final shownLive = live.where((e) => e.matches(_filter)).toList();
    final shownPast = past.where((e) => e.matches(_filter)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('履歴')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _FilterTabs(
            value: _filter,
            onChanged: (f) => setState(() => _filter = f),
          ),
          const SizedBox(height: 14),
          _SummaryCard(totalPoints: store.totalPoints, stopCount: stopCount),
          const SizedBox(height: 18),
          if (shownLive.isNotEmpty) ...[
            const _SectionHeader('このセッション'),
            _Timeline(entries: shownLive, highlighted: true),
            const SizedBox(height: 18),
          ],
          const _SectionHeader('これまでの記録'),
          _Timeline(entries: shownPast, highlighted: false),
        ],
      ),
    );
  }
}

class _FilterTabs extends StatelessWidget {
  const _FilterTabs({required this.value, required this.onChanged});

  final _Filter value;
  final ValueChanged<_Filter> onChanged;

  static const _labels = {
    _Filter.all: 'すべて',
    _Filter.stops: '一時停止',
    _Filter.rental: 'レンタサイクル',
  };

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const [
            BoxShadow(color: AppColors.cardShadow, blurRadius: 14, offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            for (final f in _Filter.values)
              Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(f),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: f == value ? AppColors.brandButton : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _labels[f]!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: f == value ? Colors.white : AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.totalPoints, required this.stopCount});

  final int totalPoints;
  final int stopCount;

  @override
  Widget build(BuildContext context) {
    Widget stat(IconData icon, Color color, String label, String value, String unit) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 6),
                  Text(label,
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: value, style: const TextStyle(fontSize: 28)),
                  TextSpan(text: ' $unit', style: const TextStyle(fontSize: 14)),
                ]),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: AppColors.brandButton,
                ),
              ),
            ],
          ),
        );

    return SoftCard(
      color: AppColors.mint,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(
        children: [
          stat(Icons.emoji_events, AppColors.gold, '保有ポイント', '$totalPoints', 'pt'),
          Container(width: 1, height: 44, color: Colors.white),
          const SizedBox(width: 18),
          stat(Icons.eco, AppColors.brand, '一時停止できた回数', '$stopCount', '回'),
        ],
      ),
    );
  }
}

/// 時系列のリスト。白いカードの中に縦の線でつなぐ。
class _Timeline extends StatelessWidget {
  const _Timeline({required this.entries, required this.highlighted});

  final List<_Entry> entries;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const SoftCard(
        child: Text('まだありません',
            style: TextStyle(fontSize: 13.5, color: AppColors.textMuted)),
      );
    }
    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      color: highlighted ? const Color(0xFFF6FCF9) : Colors.white,
      child: Column(
        children: [
          for (final (i, e) in entries.indexed)
            _TimelineTile(entry: e, isLast: i == entries.length - 1),
        ],
      ),
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.entry, required this.isLast});

  final _Entry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final points = entry.points;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 64,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (!isLast)
                  Positioned(
                    top: 44,
                    bottom: 0,
                    child: Container(width: 2, color: AppColors.mint),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _icon(entry.kind),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 12, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entry.title,
                            style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink)),
                        const SizedBox(height: 3),
                        Text(_formatTime(entry.at),
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                  if (points != null)
                    Text(
                      // 割引などで使った分はマイナスで出す。
                      '${points >= 0 ? '+' : '−'}${points.abs()} pt',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: points >= 0 ? AppColors.brand : AppColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _icon(_Kind kind) {
    Widget circle(Widget child, Color color) => Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: child,
        );

    return switch (kind) {
      _Kind.stop => circle(
          Image.asset(AppImages.stopSign, width: 22, height: 22),
          const Color(0xFFFDECEC),
        ),
      _Kind.rentalStart => circle(
          const Icon(Icons.pedal_bike, size: 18, color: AppColors.brandButton),
          AppColors.mint,
        ),
      _Kind.rentalEnd => circle(
          const Icon(Icons.check, size: 18, color: Colors.white),
          AppColors.brand,
        ),
      _Kind.discount => circle(
          const Icon(Icons.local_offer_outlined, size: 17, color: AppColors.brandButton),
          AppColors.mint,
        ),
    };
  }

  static String _formatTime(DateTime t) =>
      '${t.month}月${t.day}日 ${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 6),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: AppColors.textMuted,
          ),
        ),
      );
}
