// What a game looks like; shared by the real game and the tutorial.
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../bank.dart';
import '../feedback.dart';
import '../game.dart';
import '../store.dart';
import 'board.dart';
import 'common.dart';
import 'palette.dart';
import 'spot.dart';

class GameView extends StatelessWidget {
  const GameView({
    super.key,
    required this.game,
    required this.timer,
    this.highlight = Highlight.full,
    required this.onBack,
    required this.onSettings,
    required this.onCheck,
    required this.onDone,
  });
  final Game game;
  final bool timer;
  final Highlight highlight;
  final VoidCallback onBack, onSettings, onCheck;

  /// Called with the result of every tap.
  final ValueChanged<Fx> onDone;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(child: isWide(context) ? _sideBySide() : _stacked()),
    ),
  );

  Widget _stacked() => PhoneSized(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
      child: LayoutBuilder(
        // Everything but the grid is 212 high; the rest is shared out as space.
        builder: (context, box) => Column(
          children: [
            _header(context),
            const Spacer(flex: 2),
            _board(min(box.maxWidth, box.maxHeight - 212)),
            const Spacer(),
            _actions(),
            const SizedBox(height: 16),
            Spot(
              'digits',
              child: ListenableBuilder(
                listenable: game,
                builder: (context, _) =>
                    Row(children: [for (var d = 1; d <= 9; d++) _digit(d)]),
              ),
            ),
            const Spacer(flex: 2),
          ],
        ),
      ),
    ),
  );

  Widget _sideBySide() => Padding(
    padding: const EdgeInsets.all(16),
    child: LayoutBuilder(
      builder: (context, box) {
        const panel = 316.0, gap = 32.0;
        final side = min(min(box.maxHeight, box.maxWidth - panel - gap), 720.0);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _board(side),
            const SizedBox(width: gap),
            SizedBox(
              width: panel,
              height: min(box.maxHeight, 460),
              child: Column(
                children: [
                  _header(context),
                  const SizedBox(height: 8),
                  _actions(),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Spot(
                      'digits',
                      child: ListenableBuilder(
                        listenable: game,
                        builder: (context, _) => Column(
                          children: [
                            for (var row = 0; row < 3; row++)
                              Expanded(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (var d = 1; d <= 3; d++)
                                      _digit(row * 3 + d, large: true),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _header(BuildContext context) => SizedBox(
    height: 52,
    child: Row(
      children: [
        Spot(
          'back',
          child: IconButton(
            onPressed: onBack,
            tooltip: 'Back to menu',
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          difficultyNames[game.puzzle.difficulty],
          style: TextStyle(
            color: Palette.of(context).text,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        if (timer) Spot('timer', child: _Clock(game)),
        Spot(
          'settings',
          child: IconButton(
            onPressed: onSettings,
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
          ),
        ),
      ],
    ),
  );

  Widget _board(double side) => SizedBox.square(
    dimension: side,
    child: Spot(
      'grid',
      child: Board(
        game: game,
        digitSize: store.settings.digitSize,
        noteSize: store.settings.noteSize,
        highlight: highlight,
        onTap: (i) {
          if (!game.solved) onDone(game.tapCell(i));
        },
      ),
    ),
  );

  Widget _actions() => ListenableBuilder(
    listenable: game,
    builder: (context, _) => Row(
      children: [
        Spot(
          'marker',
          child: _Action(
            Icons.edit_outlined,
            game.marker ? 'Marker On' : 'Marker Off',
            () {
              game.toggleMarker();
              feedback(Fx.select);
            },
            on: game.marker,
          ),
        ),
        Spot(
          'markAll',
          child: _Action(Icons.apps, 'Mark all', () => onDone(game.markAll())),
        ),
        Spot(
          'undo',
          child: _Action(
            Icons.undo,
            'Undo',
            game.canUndo ? () => onDone(game.undo()) : null,
          ),
        ),
        Spot(
          'erase',
          child: _Action(
            Icons.backspace_outlined,
            'Erase',
            () => onDone(game.erase()),
            on: game.erasing,
          ),
        ),
        Spot('check', child: _Action(Icons.done_all, 'Check', onCheck)),
      ],
    ),
  );

  Widget _digit(int d, {bool large = false}) => Spot(
    'digit$d',
    child: _Digit(
      d,
      key: ValueKey(d),
      left: 9 - game.counts[d],
      on: game.digit == d,
      onTap: () => onDone(game.tapDigit(d)),
      large: large,
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.onTap, {this.on = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final color = on ? p.onAccent : p.text;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Material(
            color: on ? p.accent : p.surface,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              button: true,
              toggled: on || label == 'Marker Off' ? on : null,
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  height: 64,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: color),
                      const SizedBox(height: 4),
                      FittedBox(
                        child: Text(
                          label,
                          style: TextStyle(color: color, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Digit extends StatelessWidget {
  const _Digit(
    this.digit, {
    super.key,
    required this.left,
    required this.on,
    required this.onTap,
    this.large = false,
  });
  final int digit, left;

  /// For the 3 x 3 keys of wide screens.
  final bool large;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), done = left <= 0;
    final color = on
        ? p.onSame
        : done
        ? p.muted
        : p.entered;
    return Expanded(
      child: Padding(
        padding: large
            ? const EdgeInsets.all(3)
            : const EdgeInsets.symmetric(horizontal: 2),
        child: Opacity(
          opacity: done && !on ? 0.5 : 1,
          child: Material(
            color: on ? p.same : p.surface,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                height: 72,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    children: [
                      Text(
                        '$digit',
                        style: TextStyle(
                          color: color,
                          fontSize: large ? 38 : 30,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '${done ? 0 : left}',
                        style: TextStyle(
                          color: on ? p.onSame : p.muted,
                          fontSize: large ? 15 : 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Redraws itself once a second and nothing else.
class _Clock extends StatefulWidget {
  const _Clock(this.game);
  final Game game;

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Text(
      clock(widget.game.seconds),
      style: TextStyle(
        color: Palette.of(context).muted,
        fontSize: 18,
        fontFeatures: tabular,
      ),
    ),
  );
}
