import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../bank.dart';
import '../game.dart';
import '../feedback.dart';
import '../platform/platform.dart';
import '../store.dart';
import 'board.dart';
import 'common.dart';
import 'palette.dart';
import 'settings_page.dart';

class GamePage extends StatefulWidget {
  const GamePage({super.key, required this.id});
  final int id;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late final Session session = store.open(widget.id);
  late final Game game = session.game;
  late final AppLifecycleListener lifecycle;
  bool _asking = false;
  Timer? _clash;

  @override
  void initState() {
    super.initState();
    game
      ..digitFirst = store.settings.digitFirst
      ..resume();
    lifecycle = AppLifecycleListener(
      onInactive: game.pause,
      onResume: () {
        if (!_asking) game.resume();
      },
    );
    if (store.settings.awake) keepAwake(true);
    // The app was closed between the last digit and saving the result.
    if (game.solved) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
    }
  }

  @override
  void dispose() {
    _clash?.cancel();
    lifecycle.dispose();
    session.close();
    game.dispose();
    keepAwake(false);
    super.dispose();
  }

  void _done(Fx fx) {
    feedback(fx);
    if (fx == Fx.wrong) {
      _clash?.cancel();
      _clash = Timer(const Duration(milliseconds: 900), game.clearClash);
    }
    if (fx == Fx.solved) _finish();
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text, textAlign: TextAlign.center),
        behavior: SnackBarBehavior.floating,
        width: isWide(context) ? 280 : null,
        duration: const Duration(milliseconds: 1600),
      ),
    );

  void _check() {
    if (game.check()) {
      feedback(Fx.wrong);
    } else {
      feedback(Fx.note);
      _say('No mistakes');
    }
  }

  Future<void> _back() async {
    _asking = true;
    game.pause();
    final quit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Paused'),
        content: const Text('Quitting removes this puzzle and its progress.'),
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Quit puzzle',
              style: TextStyle(color: Palette.of(context).error),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continue later'),
          ),
        ],
      ),
    );
    _asking = false;
    if (!mounted) return;
    if (quit == null) return game.resume(); // tapped outside: keep playing
    if (quit) session.quit();
    Navigator.pop(context);
  }

  Future<void> _settings() async {
    _asking = true;
    game.pause();
    await go<void>(context, const SettingsPage());
    _asking = false;
    if (!mounted) return;
    game
      ..digitFirst = store.settings.digitFirst
      ..resume();
    keepAwake(store.settings.awake);
    setState(() {});
  }

  Future<void> _finish() async {
    final d = game.puzzle.difficulty, time = game.seconds;
    final before = store.history.stats();
    session.finish();
    final again = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Solved!'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                clock(time),
                style: const TextStyle(fontSize: 40, fontFeatures: tabular),
              ),
              const SizedBox(height: 8),
              if (before.solved[d] == 0)
                Text('Your first ${difficultyNames[d]} puzzle')
              else ...[
                Text(
                  time < before.best[d]
                      ? 'New best! Before: ${clock(before.best[d])}'
                      : 'Best: ${clock(before.best[d])}',
                ),
                Text('Average: ${clock(before.average(d))}'),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Menu'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('Another ${difficultyNames[d]}'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    final next = again == true ? store.pick(d) : -1;
    if (next < 0) return Navigator.pop(context);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => GamePage(id: next)),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && !_asking && !game.solved) _back();
    },
    child: Scaffold(
      body: SafeArea(
        child: Center(child: isWide(context) ? _sideBySide() : _stacked()),
      ),
    ),
  );

  Widget _stacked() => PhoneSized(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
      child: LayoutBuilder(
        // Everything but the grid is 212 high; the rest is shared out as space.
        builder: (context, box) => Column(
          children: [
            _header(),
            const Spacer(flex: 2),
            _board(min(box.maxWidth, box.maxHeight - 212)),
            const Spacer(),
            _actions(),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: game,
              builder: (context, _) =>
                  Row(children: [for (var d = 1; d <= 9; d++) _digit(d)]),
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
                  _header(),
                  const SizedBox(height: 8),
                  _actions(),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: game,
                      builder: (context, _) => Column(
                        children: [
                          for (var row = 0; row < 3; row++)
                            Expanded(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _header() => SizedBox(
    height: 52,
    child: Row(
      children: [
        IconButton(
          onPressed: _back,
          tooltip: 'Back to menu',
          icon: const Icon(Icons.arrow_back),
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
        if (store.settings.timer) _Clock(game),
        IconButton(
          onPressed: _settings,
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    ),
  );

  Widget _board(double side) => SizedBox.square(
    dimension: side,
    child: Board(
      game: game,
      digitSize: store.settings.digitSize,
      noteSize: store.settings.noteSize,
      onTap: (i) {
        if (!game.solved) _done(game.tapCell(i));
      },
    ),
  );

  Widget _actions() => ListenableBuilder(
    listenable: game,
    builder: (context, _) => Row(
      children: [
        _Action(Icons.edit_outlined, 'Marker', () {
          game.toggleMarker();
          feedback(Fx.select);
        }, on: game.marker),
        _Action(Icons.apps, 'Mark all', () => _done(game.markAll())),
        _Action(
          Icons.undo,
          'Undo',
          game.canUndo ? () => _done(game.undo()) : null,
        ),
        _Action(
          Icons.backspace_outlined,
          'Erase',
          () => _done(game.erase()),
          on: game.erasing,
        ),
        _Action(Icons.done_all, 'Check', _check),
      ],
    ),
  );

  Widget _digit(int d, {bool large = false}) => _Digit(
    d,
    key: ValueKey(d),
    left: 9 - game.counts[d],
    on: game.digit == d,
    onTap: () => _done(game.tapDigit(d)),
    large: large,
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
              toggled: label == 'Marker' || on ? on : null,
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
