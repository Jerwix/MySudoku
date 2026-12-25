import 'package:material_ui/material_ui.dart';

import '../game.dart';
import '../store.dart';
import 'board.dart';

/// The top three rows of a real puzzle, at the size they have in a game.
class BoardPreview extends StatefulWidget {
  const BoardPreview({super.key, this.everyColour = false});

  /// Also shows a mistake and a chosen cell.
  final bool everyColour;

  @override
  State<BoardPreview> createState() => _BoardPreviewState();
}

class _BoardPreviewState extends State<BoardPreview> {
  late final Game _game = _sample();

  Game _sample() {
    final g = Game(store.bank.load(1))..markAll();
    final empty = [
      for (var i = 0; i < 27; i++)
        if (g.cells[i] == 0) i,
    ];
    for (final (n, c) in empty.take(4).indexed) {
      final right = g.puzzle.solution[c];
      if (n == 3 && !widget.everyColour) break;
      g
        ..cell = c
        ..tapDigit(n == 3 ? right % 9 + 1 : right);
    }
    // The rarest digit in view leaves some cells without a highlight.
    g.digit = 0;
    for (var i = 0; i < 27; i++) {
      final d = g.cells[i];
      if (d != 0 && (g.digit == 0 || g.counts[d] < g.counts[g.digit])) {
        g.digit = d;
      }
    }
    g
      ..cell = widget.everyColour ? empty.last : -1
      ..showErrors = widget.everyColour;
    return g;
  }

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1 / 3,
          child: AspectRatio(
            aspectRatio: 1,
            // Its own listener: a const parent is not rebuilt.
            child: ListenableBuilder(
              listenable: store.settings,
              builder: (context, _) => Board(
                game: _game,
                digitSize: store.settings.digitSize,
                noteSize: store.settings.noteSize,
                highlight: widget.everyColour
                    ? Highlight.full
                    : store.settings.highlight,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
