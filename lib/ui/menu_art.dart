// The moving parts of the menu: a grid that solves itself and drifting digits.
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game.dart';
import '../store.dart';
import 'board.dart';
import 'palette.dart';

/// Calls [tick] every [period], but only while the menu can be seen: not in
/// the background and not under another page. The player's setting decides, not
/// the system's: on Windows, animations are often off for other reasons.
mixin _Ticks<T extends StatefulWidget> on State<T> {
  Duration get period;
  void tick();

  Timer? _timer;
  bool _shown = true;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    store.settings.addListener(_changed);
    _lifecycle = AppLifecycleListener(
      onHide: () => _update(false),
      onShow: () => _update(true),
    );
  }

  void _changed() => _update(_shown);

  void _update(bool shown) {
    _shown = shown;
    final run =
        shown &&
        TickerMode.valuesOf(context).enabled &&
        store.settings.menuMoves;
    if (run == (_timer != null)) return;
    _timer?.cancel();
    _timer = run ? Timer.periodic(period, (_) => tick()) : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update(_shown);
  }

  @override
  void dispose() {
    _timer?.cancel();
    store.settings.removeListener(_changed);
    _lifecycle.dispose();
    super.dispose();
  }
}

/// Solves a random puzzle, fades out, and fades in with the next one.
class SelfSolvingBoard extends StatefulWidget {
  const SelfSolvingBoard({super.key});

  @override
  State<SelfSolvingBoard> createState() => _SelfSolvingBoardState();
}

class _SelfSolvingBoardState extends State<SelfSolvingBoard>
    with SingleTickerProviderStateMixin, _Ticks {
  final _random = Random();
  late Game _game = _next();
  late final _fade = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 700),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_faded);

  /// Ticks the finished grid stays before it fades.
  static const _hold = 6;
  int _held = 0;

  @override
  Duration get period => const Duration(milliseconds: 200);

  Game _next() => Game(store.bank.load(_random.nextInt(store.bank.count)));

  @override
  void tick() {
    if (_fade.status == AnimationStatus.reverse) return;
    if (_game.solved) {
      if (++_held == _hold) _fade.reverse();
      return;
    }
    var c = _random.nextInt(81);
    while (_game.cells[c] != 0) {
      c = (c + 1) % 81;
    }
    _game
      ..cell = c
      ..tapDigit(_game.puzzle.solution[c])
      ..digit = 0
      ..cell = -1;
  }

  void _faded(AnimationStatus status) {
    if (status != AnimationStatus.dismissed) return;
    final old = _game;
    setState(() {
      _game = _next();
      _held = 0;
    });
    _fade.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _fade.dispose();
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FadeTransition(
      opacity: _fade.drive(
        Tween(begin: 0.0, end: 0.8).chain(CurveTween(curve: Curves.easeInOut)),
      ),
      child: Board(game: _game, digitSize: 62, noteSize: 80),
    ),
  );
}

/// Faint digits drifting slowly behind the menu.
class DriftingDigits extends StatefulWidget {
  const DriftingDigits({super.key});

  @override
  State<DriftingDigits> createState() => _DriftingDigitsState();
}

class _DriftingDigitsState extends State<DriftingDigits> with _Ticks {
  static const _count = 22;
  final _frame = ValueNotifier(0);
  late final List<_Drifter> _drifters;
  List<TextPainter>? _glyphs;

  // 30 frames a second is smooth at this speed and lets the screen idle.
  @override
  Duration get period => const Duration(milliseconds: 33);

  @override
  void initState() {
    super.initState();
    final r = Random();
    _drifters = [for (var i = 0; i < _count; i++) _Drifter(r, i % 9)];
  }

  @override
  void tick() => _frame.value++;

  void _drop() {
    for (final g in _glyphs ?? const <TextPainter>[]) {
      g.dispose();
    }
    _glyphs = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drop(); // the palette may have changed
  }

  @override
  void dispose() {
    _drop();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final glyphs = _glyphs ??= [
      for (var d = 1; d <= 9; d++)
        TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: '$d',
            style: TextStyle(
              fontSize: _Drifter.size,
              height: 1,
              fontWeight: FontWeight.w600,
              color: p.accent.withValues(alpha: p.dark ? 0.16 : 0.13),
            ),
          ),
        )..layout(),
    ];
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _DriftPainter(_drifters, glyphs, _frame),
      ),
    );
  }
}

/// Where a digit is follows from the frame number, so nothing is updated.
class _Drifter {
  _Drifter(Random r, this.glyph)
    : x = r.nextDouble(),
      y = r.nextDouble(),
      scale = 0.4 + 0.6 * r.nextDouble(),
      angle = r.nextDouble() * 2 * pi,
      spin = (r.nextDouble() - 0.5) * 0.012 {
    final way = r.nextDouble() * 2 * pi;
    final speed = 0.25 + 0.4 * r.nextDouble();
    dx = cos(way) * speed;
    dy = sin(way) * speed;
  }
  static const size = 56.0;
  final int glyph;
  final double x, y, scale, angle, spin;
  late final double dx, dy;
}

class _DriftPainter extends CustomPainter {
  _DriftPainter(this.drifters, this.glyphs, this.frame) : super(repaint: frame);
  final List<_Drifter> drifters;
  final List<TextPainter> glyphs;
  final ValueNotifier<int> frame;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = _Drifter.size; // leaves fully before coming back
    final w = size.width + 2 * edge, h = size.height + 2 * edge;
    final t = frame.value;
    for (final d in drifters) {
      final g = glyphs[d.glyph];
      canvas
        ..save()
        ..translate(
          (d.x * w + d.dx * t) % w - edge,
          (d.y * h + d.dy * t) % h - edge,
        )
        ..rotate(d.angle + d.spin * t)
        ..scale(d.scale);
      g.paint(canvas, Offset(-g.width / 2, -g.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_DriftPainter old) => !identical(glyphs, old.glyphs);
}
