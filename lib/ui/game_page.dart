import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../bank.dart';
import '../game.dart';
import '../feedback.dart';
import '../platform/platform.dart';
import '../store.dart';
import 'common.dart';
import 'game_view.dart';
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
    child: GameView(
      game: game,
      timer: store.settings.timer,
      highlight: store.settings.highlight,
      onBack: _back,
      onSettings: _settings,
      onCheck: _check,
      onDone: _done,
    ),
  );
}
