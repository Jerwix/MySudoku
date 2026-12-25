// How to play: a demo game, explained one button at a time.
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../game.dart';
import '../platform/platform.dart';
import '../store.dart';
import 'game_view.dart';
import 'palette.dart';
import 'settings_page.dart';
import 'spot.dart';

class _Step {
  const _Step(
    this.spot,
    this.title,
    this.text, {
    this.before,
    this.then,
    this.cells = false,
    this.settings = false,
  });

  /// The [Spot] that stays lit.
  final String spot;
  final String title, text;

  /// The state of the demo game, and what is then shown happening in it.
  final void Function(_Demo)? before, then;

  /// Whether the cell the demo plays in is lit too.
  final bool cells;

  /// Whether this is about the Settings page.
  final bool settings;
}

/// A game that is never saved, with some cells and digits to show things with.
class _Demo {
  _Demo() : game = Game(store.bank.load(0)) {
    // An empty cell with three candidates, high enough on the grid that the
    // text above the buttons does not cover it on a phone.
    var best = 1 << 20;
    for (var c = 0; c < 81; c++) {
      if (game.cells[c] != 0) continue;
      final can = [
        for (var d = 1; d <= 9; d++)
          if (!_near(c).contains(d)) d,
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
    taken = _near(cell).first;
  }

  Set<int> _near(int c) => {
    for (var k = 0; k < 20; k++)
      if (game.cells[peers[c * 20 + k]] != 0) game.cells[peers[c * 20 + k]],
  };

  final Game game;
  late int cell;
  late final int right, wrong, taken;
  late List<int> candidates;

  void select() => game.tapCell(cell);
  void put(int d) => game.tapDigit(d);
  void write() {
    game.toggleMarker();
    candidates.forEach(put);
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
    'Tap an empty cell to select it, then tap a digit to put it in. '
        'The small number shows how many of that digit are still missing.',
    before: (d) => d.select(),
    then: (d) => d.put(d.right),
    cells: true,
  ),
  _Step(
    'grid',
    'Highlighting',
    'Tap a digit on the grid to light up all the others like it, with every '
        'row, column and box they cover. That digit can only go in a cell '
        'left uncoloured.',
    then: (d) => d.game.tapCell(d.game.cells.indexOf(d.taken)),
  ),
  _Step(
    'grid',
    'Not allowed',
    'A digit that is already in the same row, column or box cannot be put '
        'in. The ones in the way flash red.',
    before: (d) => d.select(),
    then: (d) => d.put(d.taken),
  ),
  _Step(
    'marker',
    'Marker',
    'When it is On, digits go in as small notes: what a cell could still be. '
        'Use it when you are not sure yet. Tap it again to turn it Off and '
        'put in real digits.',
    before: (d) => d.select(),
    then: (d) => d.write(),
    cells: true,
  ),
  _Step(
    'markAll',
    'Mark all',
    'Writes every possible note in every empty cell, so you do not have to. '
        'It replaces your own notes; Undo brings them back.',
    then: (d) => d.game.markAll(),
  ),
  _Step(
    'undo',
    'Undo',
    'Takes back your last move. Tap it again to go further back, all the way '
        'to the start, even in a game you continue another day.',
    before: (d) => d
      ..select()
      ..put(d.right),
    then: (d) => d.game.undo(),
    cells: true,
  ),
  _Step(
    'erase',
    'Erase',
    'Clears the digit or the notes in the selected cell.',
    before: (d) => d
      ..select()
      ..write()
      ..game.toggleMarker(),
    then: (d) => d.game.erase(),
    cells: true,
  ),
  _Step(
    'check',
    'Check',
    'Mistakes are never shown on their own. Check marks the wrong digits in '
        'red until your next tap. Your profile shows how many puzzles you '
        'solved without it.',
    before: (d) => d
      ..select()
      ..put(d.wrong),
    then: (d) => d.game.check(),
    cells: true,
  ),
  _Step(
    'timer',
    'Timer',
    'How long you have played. It stops while you are in Settings or away '
        'from the game.',
    before: (d) => d.game.resume(),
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

  /// Where the lit parts are: the button and, for some steps, a cell.
  Rect? _spot, _cell;
  bool _looking = false;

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

  /// Shows the step happening, over and over.
  void _play() {
    _timer?.cancel();
    _demo = _Demo();
    _step.before?.call(_demo);
    final then = _step.then;
    if (then == null) return;
    _timer = Timer(const Duration(milliseconds: 1100), () {
      then(_demo);
      _timer = Timer(const Duration(milliseconds: 2600), () => setState(_play));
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

    final spot = place(target).inflate(4).intersect(Offset.zero & stack.size);
    Rect? cell;
    if (_step.cells) {
      final grid = place(_keys['grid']!.currentContext!), c = grid.width / 9;
      cell = Rect.fromLTWH(
        grid.left + _demo.cell % 9 * c,
        grid.top + _demo.cell ~/ 9 * c,
        c,
        c,
      ).inflate(3);
    }
    if (spot != _spot || cell != _cell) {
      setState(() {
        _spot = spot;
        _cell = cell;
      });
    }
    if (_step.settings) _look();
  }

  @override
  Widget build(BuildContext context) {
    MediaQuery.sizeOf(context); // look again when the window changes
    _look();
    final p = Palette.of(context), spot = _spot;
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
              builder: (context, rect, _) =>
                  CustomPaint(painter: _Dim([rect!, ?_cell], p.accent)),
            ),
          ),
          Positioned.fill(
            child: SafeArea(
              child: CustomSingleChildLayout(
                delegate: _Beside(
                  spot.shift(-MediaQuery.paddingOf(context).topLeft),
                ),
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

/// Darkens everything but the [lit] parts.
class _Dim extends CustomPainter {
  _Dim(this.lit, this.line);
  final List<Rect> lit;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final holes = Path();
    for (final r in lit) {
      holes.addRRect(RRect.fromRectAndRadius(r, const Radius.circular(10)));
    }
    canvas
      ..drawPath(
        // Even-odd: a part inside two outlines is left out.
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addPath(holes, Offset.zero),
        Paint()..color = const Color(0xB8000000),
      )
      ..drawPath(
        holes,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Dim old) => true;
}

/// Puts the text next to [spot]: below it, above it, or beside it.
class _Beside extends SingleChildLayoutDelegate {
  _Beside(this.spot);
  final Rect spot;
  static const _gap = 12.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) =>
      BoxConstraints(maxWidth: min(328, box.maxWidth - 2 * _gap));

  @override
  Offset getPositionForChild(Size size, Size child) {
    double fit(double at, double child, double size) =>
        max(_gap, min(at, size - child - _gap));
    final x = fit(spot.center.dx - child.width / 2, child.width, size.width);
    final y = fit(spot.center.dy - child.height / 2, child.height, size.height);
    final needsY = child.height + 2 * _gap, needsX = child.width + 2 * _gap;
    if (size.height - spot.bottom >= needsY) {
      return Offset(x, spot.bottom + _gap);
    }
    if (spot.top >= needsY) return Offset(x, spot.top - _gap - child.height);
    if (size.width - spot.right >= needsX) return Offset(spot.right + _gap, y);
    if (spot.left >= needsX) return Offset(spot.left - _gap - child.width, y);
    return Offset(x, size.height - child.height - _gap);
  }

  @override
  bool shouldRelayout(_Beside old) => spot != old.spot;
}
