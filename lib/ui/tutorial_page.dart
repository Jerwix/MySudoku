// How to play: a demo game, explained one button at a time.
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../game.dart';
import '../platform/platform.dart';
import '../store.dart';
import 'game_view.dart';
import 'palette.dart';
import 'settings_page.dart';
import 'spot.dart';

/// Something the demo taps or lights up: a [Spot] by name, or a cell by number.
typedef _Part = Object;

class _Step {
  const _Step(
    this.spot,
    this.title,
    this.text, {
    this.start = _none,
    this.taps = _none,
    this.also = _none,
    this.settings = false,
  });

  /// The [Spot] this is about.
  final String spot;
  final String title, text;

  /// Taps already made when the step begins, and those the player then sees.
  final List<_Part> Function(_Demo) start, taps;

  /// What else has to be seen.
  final List<_Part> Function(_Demo) also;

  /// Whether this is about the Settings page.
  final bool settings;

  static List<_Part> _none(_Demo _) => const [];
}

/// A game that is never saved, with some cells and digits to show things with.
class _Demo {
  _Demo() : game = Game(store.bank.load(0)) {
    // An empty cell with three candidates, near the top so that the text fits
    // below it on a phone.
    var best = 1 << 20;
    for (var c = 0; c < 81; c++) {
      if (game.cells[c] != 0) continue;
      final can = [
        for (var d = 1; d <= 9; d++)
          if (_same(c, d).isEmpty) d,
      ];
      final far =
          (can.length - 3).abs() * 100 + (c ~/ 9 - 1).abs() + (c % 9 - 4).abs();
      if (far < best) {
        best = far;
        cell = c;
        candidates = can;
      }
    }
    right = game.puzzle.solution[cell];
    wrong = candidates.firstWhere((d) => d != right);
    // The refused digit: the more in the way the better, but all near the top.
    var most = -100;
    for (var d = 1; d <= 9; d++) {
      final found = _same(cell, d);
      if (found.isEmpty) continue;
      final score = found.length - 10 * (found.last ~/ 9);
      if (score > most) {
        most = score;
        taken = d;
        clash = found;
      }
    }
  }

  /// The cells that see [c] and hold [d], from the top.
  List<int> _same(int c, int d) => [
    for (var k = 0; k < 20; k++)
      if (game.cells[peers[c * 20 + k]] == d) peers[c * 20 + k],
  ];

  final Game game;

  /// An empty cell, its digit, and one that fits for now but is wrong.
  late int cell;
  late final int right, wrong;
  late List<int> candidates;

  /// A digit that cannot go in [cell], and the cells that forbid it.
  late int taken;
  late List<int> clash;

  void tap(_Part part) {
    switch (part) {
      case final int cell:
        game.tapCell(cell);
      case 'marker':
        game.toggleMarker();
      case 'markAll':
        game.markAll();
      case 'undo':
        game.undo();
      case 'erase':
        game.erase();
      case 'check':
        game.check();
      case final String digit:
        game.tapDigit(int.parse(digit.substring(5)));
    }
  }
}

final _steps = [
  const _Step(
    'grid',
    'The goal',
    'Fill the grid so that every row, every column and every 3 × 3 box has '
        'the digits 1 to 9, each exactly once. The digits already there '
        'cannot be changed.',
  ),
  _Step(
    'digits',
    'Digits',
    'Tap an empty cell, then the digit for it. This can be changed in the '
        'settings. The small number shows how many of that digit are still '
        'missing.',
    taps: (d) => [d.cell, 'digit${d.right}'],
  ),
  _Step(
    'grid',
    'Highlighting',
    'Tap a digit on the grid to light up all the others like it, with every '
        'row, column and box they cover. That digit can only go in a cell '
        'left uncoloured. This can be changed in the settings.',
    taps: (d) => [d.clash.first],
  ),
  _Step(
    'digits',
    'Not allowed',
    'A digit that is already in the same row, column or box cannot be put '
        'in. The ones in the way flash red.',
    taps: (d) => [d.cell, 'digit${d.taken}'],
    also: (d) => d.clash,
  ),
  _Step(
    'marker',
    'Marker',
    'When it is On, digits go in as small notes: what a cell could still be. '
        'Use it when you are not sure yet. Tap it again to turn it Off and '
        'put in real digits.',
    start: (d) => [d.cell],
    taps: (d) => ['marker', for (final c in d.candidates) 'digit$c'],
    also: (d) => [d.cell],
  ),
  _Step(
    'markAll',
    'Mark all',
    'Writes every possible note in every empty cell, so you do not have to. '
        'It replaces your own notes; Undo brings them back.',
    taps: (d) => ['markAll'],
  ),
  _Step(
    'undo',
    'Undo',
    'Takes back your last move. Tap it again to go further back, all the way '
        'to the start, even in a game you continue another day.',
    start: (d) => [d.cell, 'digit${d.right}'],
    taps: (d) => ['undo'],
    also: (d) => [d.cell],
  ),
  _Step(
    'erase',
    'Erase',
    'Clears the digit or the notes in the selected cell. With Number first, '
        'turn it on, then tap the cells to clear.',
    start: (d) => [
      d.cell,
      'marker',
      for (final c in d.candidates) 'digit$c',
      'marker',
    ],
    taps: (d) => ['erase'],
    also: (d) => [d.cell],
  ),
  _Step(
    'check',
    'Check',
    'Mistakes are never shown on their own. Check marks the wrong digits in '
        'red until your next tap. Your profile shows how many puzzles you '
        'solved without it.',
    start: (d) => [d.cell, 'digit${d.wrong}'],
    taps: (d) => ['check'],
    also: (d) => [d.cell],
  ),
  const _Step(
    'timer',
    'Timer',
    'How long you have played. It stops while you are in Settings or away '
        'from the game.',
  ),
  const _Step(
    'back',
    'Back',
    'Leaves the game. Continue later keeps it under Continue in the menu, '
        'next to any others you have started. Quit puzzle removes it.',
  ),
  const _Step(
    'settings',
    'Settings',
    'Opens the settings without leaving the game. Here is what is in them.',
  ),
  const _Step(
    'colours',
    'Colours',
    'Tap a theme to use it. More has all of them: there you can change their '
        'order and make your own.',
    settings: true,
  ),
  const _Step(
    'fonts',
    'Font size',
    'Makes the digits and the notes larger or smaller. The small grid shows '
        'how they will look.',
    settings: true,
  ),
  const _Step(
    'order',
    'Cell first or Number first',
    'Cell first: select a cell, then the digit for it. Number first: choose '
        'a digit, then tap every cell it goes in, which is faster when you '
        'fill in many of the same. Erase then works like a digit too.',
    settings: true,
  ),
  const _Step(
    'highlight',
    'Highlight',
    'What lights up for the chosen digit. Full: the digit and every row, '
        'column and box it covers. Limited: only the cells that have it. '
        'None: nothing.',
    settings: true,
  ),
  const _Step(
    'Show timer',
    'Show timer',
    'Turn it off to play without seeing the time. It is still counted for '
        'your statistics.',
    settings: true,
  ),
  const _Step(
    'Keep screen on',
    'Keep screen on',
    'Stops the screen from turning off while you think.',
    settings: true,
  ),
  const _Step(
    'Sound',
    'Sound',
    'A short sound when you tap, and another when you solve the puzzle.',
    settings: true,
  ),
  if (canVibrate)
    const _Step(
      'Vibration',
      'Vibration',
      'A light vibration when you tap.',
      settings: true,
    ),
  const _Step(
    'Menu animation',
    'Menu animation',
    'The grid that solves itself and the digits that drift behind the menu. '
        'Turn it off for a still menu.',
    settings: true,
  ),
];

class TutorialPage extends StatefulWidget {
  const TutorialPage({super.key});

  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<TutorialPage> {
  final _keys = <String, GlobalKey>{};
  final _stack = GlobalKey();
  int _at = 0;
  late _Demo _demo;
  Timer? _timer;

  /// Where the parts are that this step is about, the main one first.
  Map<_Part, Rect> _lit = const {};
  bool _looking = false;

  /// The part being tapped, and how many taps there were so far.
  _Part? _tapped;
  int _taps = 0;

  _Step get _step => _steps[_at];

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _go(int to) {
    if (to == _steps.length) return Navigator.pop(context);
    setState(() {
      _at = to;
      _play();
    });
  }

  /// Shows the step happening, one tap at a time, over and over.
  void _play() {
    _timer?.cancel();
    _tapped = null;
    _demo = _Demo();
    _step.start(_demo).forEach(_demo.tap);
    if (_step.spot == 'timer') _demo.game.resume();
    final taps = _step.taps(_demo);
    if (taps.isNotEmpty) _after(900, () => _tap(taps, 0));
  }

  void _after(int ms, VoidCallback then) =>
      _timer = Timer(Duration(milliseconds: ms), then);

  void _tap(List<_Part> taps, int i) {
    if (i == taps.length) return _after(2400, () => setState(_play));
    setState(() {
      _tapped = taps[i];
      _taps++;
    });
    _after(_Finger.down, () {
      _demo.tap(taps[i]);
      _after(900, () => _tap(taps, i + 1));
    });
  }

  /// Finds the lit parts once they are laid out. Scrolling to one takes a
  /// frame, so it looks again until nothing moves.
  void _look() {
    if (_looking) return;
    _looking = true;
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  void _measure(_) {
    _looking = false;
    if (!mounted) return;
    final target = _keys[_step.spot]?.currentContext;
    final stack = _stack.currentContext?.findRenderObject() as RenderBox?;
    if (target == null || stack == null) return;
    if (_step.settings) Scrollable.ensureVisible(target, alignment: 0.3);
    Rect place(BuildContext c) {
      final box = c.findRenderObject()! as RenderBox;
      return box.localToGlobal(Offset.zero, ancestor: stack) & box.size;
    }

    final lit = <_Part, Rect>{
      _step.spot: place(target).inflate(4).intersect(Offset.zero & stack.size),
    };
    for (final part in {..._step.taps(_demo), ..._step.also(_demo)}) {
      if (part == _step.spot) continue;
      if (part is String) {
        lit[part] = place(_keys[part]!.currentContext!);
      } else if (part is int) {
        final grid = place(_keys['grid']!.currentContext!), c = grid.width / 9;
        lit[part] = Rect.fromLTWH(
          grid.left + part % 9 * c,
          grid.top + part ~/ 9 * c,
          c,
          c,
        ).inflate(2);
      }
    }
    if (!mapEquals(lit, _lit)) setState(() => _lit = lit);
    if (_step.settings) _look();
  }

  @override
  Widget build(BuildContext context) {
    MediaQuery.sizeOf(context); // look again when the window changes
    _look();
    final p = Palette.of(context), spot = _lit[_step.spot];
    final finger = _lit[_tapped];
    return Stack(
      key: _stack,
      children: [
        ExcludeSemantics(
          child: ExcludeFocus(
            child: AbsorbPointer(
              child: Spots(
                keys: _keys,
                child: _step.settings
                    ? const SettingsPage()
                    : GameView(
                        game: _demo.game,
                        timer: true,
                        onBack: () {},
                        onSettings: () {},
                        onCheck: () {},
                        onDone: (_) {},
                      ),
              ),
            ),
          ),
        ),
        if (spot != null) ...[
          Positioned.fill(
            child: TweenAnimationBuilder(
              tween: RectTween(end: spot),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              builder: (context, rect, _) => CustomPaint(
                painter: _Dim([rect!, ..._lit.values.skip(1)], p.accent),
              ),
            ),
          ),
          if (finger != null)
            Positioned.fromRect(
              rect: Rect.fromCircle(center: finger.center, radius: 40),
              child: _Finger(key: ValueKey(_taps), p.selected),
            ),
          Positioned.fill(
            child: SafeArea(
              child: CustomSingleChildLayout(
                delegate: _Beside([
                  for (final r in _lit.values)
                    r.shift(-MediaQuery.paddingOf(context).topLeft),
                ]),
                child: _bubble(p),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _bubble(Palette p) => Material(
    color: p.surface,
    elevation: 6,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _step.title,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${_at + 1} / ${_steps.length}',
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              _step.text,
              style: TextStyle(color: p.text, fontSize: 15, height: 1.35),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  foregroundColor: p.muted,
                  padding: EdgeInsets.zero,
                ),
                child: const Text('Quit tutorial'),
              ),
              const Spacer(),
              TextButton(
                onPressed: _at == 0 ? null : () => _go(_at - 1),
                child: const Text('Back'),
              ),
              TextButton(
                onPressed: () => _go(_at + 1),
                child: Text(_at == _steps.length - 1 ? 'Done' : 'Next'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// A tap: a ring closes in, rests on the part, then spreads out and fades.
class _Finger extends StatefulWidget {
  const _Finger(this.color, {super.key});
  final Color color;

  /// How long until it touches, in ms.
  static const down = 650;
  static const _rest = 250, _all = down + _rest + 400;

  @override
  State<_Finger> createState() => _FingerState();
}

class _FingerState extends State<_Finger> with SingleTickerProviderStateMixin {
  // It explains the step, so it takes its time even where the system asks for
  // less motion; animations are otherwise nearly skipped there.
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _Finger._all),
    animationBehavior: AnimationBehavior.preserve,
  )..forward();

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _time,
    builder: (context, _) {
      final ms = _time.value * _Finger._all;
      final near = Curves.easeOut.transform(min(1, ms / _Finger.down));
      final away = max(0.0, ms - _Finger.down - _Finger._rest) / 400;
      final alpha = min(1.0, near * 2) * (1 - away);
      final size = 76 - 40 * near + 36 * away;
      final white = Colors.white.withValues(alpha: alpha);
      return Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: 0.45 * near * alpha),
            border: Border.all(
              color: widget.color.withValues(alpha: alpha),
              width: 4,
            ),
            // A light edge keeps it clear of the dark and of any digit.
            boxShadow: [
              BoxShadow(
                color: white,
                spreadRadius: 2,
                blurStyle: BlurStyle.outer,
                blurRadius: 1,
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Darkens everything but the [lit] parts.
class _Dim extends CustomPainter {
  _Dim(this.lit, this.line);
  final List<Rect> lit;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    RRect round(Rect r) => RRect.fromRectAndRadius(r, const Radius.circular(8));
    final clear = Paint()..blendMode = BlendMode.clear;
    canvas
      ..saveLayer(Offset.zero & size, Paint())
      ..drawColor(const Color(0xB8000000), BlendMode.src);
    for (final r in lit) {
      canvas.drawRRect(round(r), clear);
    }
    canvas.restore();
    final edge = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final r in lit) {
      final inside = lit.first != r && lit.first.contains(r.center);
      if (!inside) canvas.drawRRect(round(r), edge);
    }
  }

  @override
  bool shouldRepaint(_Dim old) => true;
}

/// Puts the text where it covers as little as possible of the [lit] parts,
/// and as close to the first of them as it can.
class _Beside extends SingleChildLayoutDelegate {
  _Beside(this.lit);
  final List<Rect> lit;
  static const _gap = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) =>
      BoxConstraints(maxWidth: min(328, box.maxWidth - 2 * _gap));

  @override
  Offset getPositionForChild(Size size, Size child) {
    final w = child.width, h = child.height, main = lit.first;
    final xs = [main.center.dx - w / 2];
    final ys = [main.center.dy - h / 2];
    for (final r in lit) {
      xs.addAll([r.left - _gap - w, r.right + _gap]);
      ys.addAll([r.top - _gap - h, r.bottom + _gap]);
    }
    double inside(double at, double child, double size) =>
        max(_gap, min(at, size - child - _gap));
    var best = Offset.zero, least = double.infinity;
    for (final x in xs) {
      for (final y in ys) {
        final at = Offset(inside(x, w, size.width), inside(y, h, size.height));
        final box = (at & child).inflate(4);
        var cost = (box.center - main.center).distance;
        for (final r in lit) {
          final over = box.intersect(r);
          if (over.width > 0 && over.height > 0) {
            // Covering all of a small part is worse than some of a large one.
            cost += 1000 + 9000 * over.width * over.height / r.width / r.height;
          }
        }
        if (cost < least) {
          least = cost;
          best = at;
        }
      }
    }
    return best;
  }

  @override
  bool shouldRelayout(_Beside old) => !listEquals(lit, old.lit);
}
