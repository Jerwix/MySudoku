import 'package:material_ui/material_ui.dart';

import '../game.dart';
import '../store.dart';
import 'palette.dart';

/// The whole grid as one painter: no widget per cell, and a move repaints
/// only this layer.
class Board extends StatefulWidget {
  const Board({
    super.key,
    required this.game,
    required this.digitSize,
    required this.noteSize,
    this.highlight = Highlight.full,
    this.onTap,
  });
  final Game game;
  final int digitSize, noteSize;
  final Highlight highlight;
  final void Function(int cell)? onTap;

  @override
  State<Board> createState() => _BoardState();
}

class _BoardState extends State<Board> {
  _Glyphs? _glyphs;

  @override
  void dispose() {
    _glyphs?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        // Whole pixels per cell keep every line equally sharp.
        final cell = (box.biggest.shortestSide * dpr / 9).floor() / dpr;
        final old = _glyphs;
        if (old == null ||
            !old.matches(palette, cell, widget.digitSize, widget.noteSize)) {
          _glyphs = _Glyphs(palette, cell, widget.digitSize, widget.noteSize);
          if (old != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
          }
        }
        final tap = widget.onTap;
        return Center(
          child: GestureDetector(
            onTapDown: tap == null
                ? null
                : (t) {
                    final x = t.localPosition.dx ~/ cell;
                    final y = t.localPosition.dy ~/ cell;
                    if (x >= 0 && x < 9 && y >= 0 && y < 9) tap(y * 9 + x);
                  },
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.square(cell * 9),
                painter: _BoardPainter(
                  widget.game,
                  _glyphs!,
                  dpr,
                  widget.highlight,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Each digit is laid out once per style, then only drawn.
class _Glyphs {
  _Glyphs(this.palette, this.cell, this.digitSize, this.noteSize);
  final Palette palette;
  final double cell;
  final int digitSize, noteSize;
  final _cache = List<TextPainter?>.filled(70, null);

  static const given = 0, entered = 1, sameGiven = 2, sameEntered = 3;
  static const error = 4, note = 5, sameNote = 6;

  bool matches(Palette p, double c, int d, int n) =>
      p == palette && c == cell && d == digitSize && n == noteSize;

  TextPainter get(int style, int digit) =>
      _cache[style * 10 + digit] ??= TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: '$digit',
          style: TextStyle(
            height: 1,
            fontSize: style >= note
                ? cell / 3 * noteSize / 100
                : cell * digitSize / 100,
            fontWeight: switch (style) {
              given || sameGiven => FontWeight.w600,
              sameNote => FontWeight.w700,
              _ => FontWeight.w400,
            },
            color: switch (style) {
              given => palette.given,
              entered => palette.entered,
              error => palette.error,
              note => palette.note,
              _ => palette.onSame,
            },
          ),
        ),
      )..layout();

  void draw(Canvas canvas, int style, int digit, double cx, double cy) {
    final t = get(style, digit);
    t.paint(canvas, Offset(cx - t.width / 2, cy - t.height / 2));
  }

  void dispose() {
    for (final t in _cache) {
      t?.dispose();
    }
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.game, this.glyphs, this.dpr, this.highlight)
    : super(repaint: game);
  final Game game;
  final _Glyphs glyphs;
  final double dpr;
  final Highlight highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final p = glyphs.palette, c = glyphs.cell;
    final d = highlight == Highlight.none ? 0 : game.digit;
    final cells = game.cells, notes = game.notes;
    final fill = Paint()..color = p.surface;
    canvas.drawRect(Offset.zero & size, fill);

    var rows = 0, cols = 0, boxes = 0;
    if (d != 0 && highlight == Highlight.full) {
      for (var i = 0; i < 81; i++) {
        if (cells[i] != d) continue;
        rows |= 1 << i ~/ 9;
        cols |= 1 << i % 9;
        boxes |= 1 << boxOf(i);
      }
    }
    final third = c / 3;
    for (var i = 0; i < 81; i++) {
      final r = i ~/ 9, k = i % 9, x = k * c, y = r * c, v = cells[i];
      final wrong =
          game.showErrors && game.isError(i) || game.clash.contains(i);
      final same = d != 0 && v == d;
      final seen = (rows >> r | cols >> k | boxes >> boxOf(i)) & 1 != 0;
      if (wrong || same || seen) {
        fill.color = wrong
            ? p.errorFill
            : same
            ? p.same
            : p.seen;
        canvas.drawRect(Rect.fromLTWH(x, y, c, c), fill);
      }
      if (v != 0) {
        final given = game.puzzle.givens[i] != 0;
        glyphs.draw(
          canvas,
          wrong
              ? _Glyphs.error
              : same
              ? (given ? _Glyphs.sameGiven : _Glyphs.sameEntered)
              : (given ? _Glyphs.given : _Glyphs.entered),
          v,
          x + c / 2,
          y + c / 2,
        );
        continue;
      }
      for (var m = notes[i]; m != 0; m &= m - 1) {
        final n = (m & -m).bitLength;
        final cx = x + ((n - 1) % 3 + 0.5) * third;
        final cy = y + ((n - 1) ~/ 3 + 0.5) * third;
        if (n == d) {
          fill.color = p.same;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(cx, cy),
                width: third * 0.94,
                height: third * 0.94,
              ),
              Radius.circular(third * 0.25),
            ),
            fill,
          );
        }
        glyphs.draw(
          canvas,
          n == d ? _Glyphs.sameNote : _Glyphs.note,
          n,
          cx,
          cy,
        );
      }
    }

    final thin = Paint()
      ..color = p.line
      ..strokeWidth = 1;
    final bold = Paint()
      ..color = p.boldLine
      ..strokeWidth = 2;
    for (final heavy in const [false, true]) {
      for (var i = 0; i <= 9; i++) {
        if ((i % 3 == 0) != heavy) continue;
        final at = i * c, paint = heavy ? bold : thin;
        canvas.drawLine(Offset(at, 0), Offset(at, size.height), paint);
        canvas.drawLine(Offset(0, at), Offset(size.width, at), paint);
      }
    }
    if (game.cell >= 0) {
      canvas.drawRect(
        Rect.fromLTWH(game.cell % 9 * c, game.cell ~/ 9 * c, c, c).deflate(0.5),
        Paint()
          ..color = p.selected
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) =>
      game != old.game ||
      !identical(glyphs, old.glyphs) ||
      dpr != old.dpr ||
      highlight != old.highlight;
}
