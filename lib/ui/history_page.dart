import 'package:material_ui/material_ui.dart';

import '../bank.dart';
import '../game.dart';
import '../store.dart';
import 'board.dart';
import 'common.dart';
import 'game_page.dart';
import 'mini_board.dart';
import 'palette.dart';

String checksText(int n) => switch (n) {
  0 => 'no checks',
  1 => '1 check',
  _ => '$n checks',
};

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  int _filter = -1;

  @override
  Widget build(BuildContext context) {
    final h = store.history, p = Palette.of(context);
    final shown = [
      for (var i = h.length - 1; i >= 0; i--)
        if (_filter < 0 || h.difficulty(i) == _filter) i,
    ];
    return TitledPage(
      title: 'History',
      action: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _filter,
          dropdownColor: p.surface,
          borderRadius: BorderRadius.circular(12),
          style: TextStyle(color: p.text, fontSize: 16),
          iconEnabledColor: p.muted,
          items: [
            for (var d = -1; d < 4; d++)
              DropdownMenuItem(
                value: d,
                child: Text(d < 0 ? 'All' : difficultyNames[d]),
              ),
          ],
          onChanged: (d) => setState(() => _filter = d!),
        ),
      ),
      child: shown.isEmpty
          ? Empty(
              _filter < 0
                  ? 'Solved puzzles will appear here.'
                  : 'No ${difficultyNames[_filter]} puzzles solved yet.',
            )
          : ListView.builder(
              itemCount: shown.length,
              itemExtent: 72,
              itemBuilder: (context, k) {
                final i = shown[k];
                final puzzle = store.bank.load(h.id(i));
                return ListTile(
                  leading: MiniBoard(
                    cells: puzzle.solution,
                    givens: puzzle.givens,
                  ),
                  title: Text(difficultyNames[h.difficulty(i)]),
                  subtitle: Text(
                    '${date(h.finishedAt(i))} · ${checksText(h.checks(i))}',
                  ),
                  trailing: Text(
                    clock(h.seconds(i)),
                    style: const TextStyle(fontSize: 17, fontFeatures: tabular),
                  ),
                  onTap: () async {
                    await go<void>(context, SolvedPage(entry: i));
                    if (mounted) setState(() {});
                  },
                );
              },
            ),
    );
  }
}

class SolvedPage extends StatefulWidget {
  const SolvedPage({super.key, required this.entry});
  final int entry;

  @override
  State<SolvedPage> createState() => _SolvedPageState();
}

class _SolvedPageState extends State<SolvedPage> {
  late final Game _game = Game.finished(
    store.bank.load(store.history.id(widget.entry)),
  );

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = store.history, i = widget.entry, id = _game.puzzle.id;
    final muted = TextStyle(color: Palette.of(context).muted, fontSize: 15);
    return TitledPage(
      title: difficultyNames[_game.puzzle.difficulty],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 20),
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Board(
              game: _game,
              digitSize: store.settings.digitSize,
              noteSize: store.settings.noteSize,
              highlight: store.settings.highlight,
              onTap: _game.tapCell,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  clock(h.seconds(i)),
                  style: const TextStyle(fontSize: 36, fontFeatures: tabular),
                ),
                const SizedBox(height: 4),
                Text(
                  '${date(h.finishedAt(i))} · ${checksText(h.checks(i))}',
                  style: muted,
                ),
                Text(
                  'Puzzle $id · rating ${_game.puzzle.rating / 10}',
                  style: muted,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute<void>(builder: (_) => GamePage(id: id)),
                  ),
                  child: const Text('Play again'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
