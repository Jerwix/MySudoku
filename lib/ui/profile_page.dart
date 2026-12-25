import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../bank.dart';
import '../store.dart';
import 'common.dart';
import 'palette.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), s = store.history.stats();
    final muted = TextStyle(color: p.muted, fontSize: 13);
    Widget card(Widget child) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
    Widget figure(String value, String label) => Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
          ),
          Text(label, style: muted, textAlign: TextAlign.center),
        ],
      ),
    );
    TableRow row(List<String> cells, {TextStyle? style}) => TableRow(
      children: [
        for (final (i, c) in cells.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text(
              c,
              textAlign: i == 0 ? TextAlign.left : TextAlign.right,
              style:
                  style ?? const TextStyle(fontSize: 15, fontFeatures: tabular),
            ),
          ),
      ],
    );
    final busiest = s.activity.reduce(max);
    return TitledPage(
      title: 'Profile',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          card(
            Column(
              children: [
                Row(
                  children: [
                    figure('${s.total}', 'solved'),
                    figure(
                      s.total == 0 ? '–' : '${s.unaided * 100 ~/ s.total}%',
                      'without Check',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    figure('${s.streak}', 'days in a row'),
                    figure('${s.bestStreak}', 'longest streak'),
                  ],
                ),
              ],
            ),
          ),
          card(
            Table(
              columnWidths: const {0: FlexColumnWidth(1.4)},
              children: [
                row(['', 'Solved', 'Average', 'Best'], style: muted),
                for (var d = 0; d < 4; d++)
                  row([
                    difficultyNames[d],
                    '${s.solved[d]}',
                    s.solved[d] == 0 ? '–' : clock(s.average(d)),
                    s.solved[d] == 0 ? '–' : clock(s.best[d]),
                  ]),
              ],
            ),
          ),
          card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Last 5 weeks', style: TextStyle(fontSize: 15)),
                Text(
                  'Puzzles solved each day; the last one is today',
                  style: muted,
                ),
                const SizedBox(height: 12),
                for (var w = 0; w < 5; w++)
                  Row(
                    children: [
                      for (var d = 0; d < 7; d++)
                        Expanded(child: _Day(s.activity[w * 7 + d], busiest)),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day(this.count, this.busiest);
  final int count, busiest;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final share = busiest == 0 ? 0.0 : count / busiest;
    return Container(
      height: 32,
      margin: const EdgeInsets.all(2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: count == 0 ? p.background : Color.lerp(p.seen, p.same, share),
        borderRadius: BorderRadius.circular(6),
      ),
      child: count == 0
          ? null
          : Text(
              '$count',
              style: TextStyle(
                fontSize: 13,
                color: share > 0.5 ? p.onSame : p.text,
              ),
            ),
    );
  }
}
