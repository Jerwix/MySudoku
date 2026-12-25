import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// A thumbnail of a grid for list rows.
class MiniBoard extends StatelessWidget {
  const MiniBoard({super.key, required this.cells, required this.givens});
  final Uint8List cells, givens;

  static const size = 54.0, _cell = size / 9;

  // All rows share one set of 18 tiny digits, laid out once per palette.
  static Palette? _palette;
  static late List<TextPainter> _digits;

  static List<TextPainter> _glyphs(Palette p) {
    if (!identical(p, _palette)) {
      _palette = p;
      _digits = [
        for (final (colour, weight) in [
          (p.entered, FontWeight.w500),
          (p.given, FontWeight.w700),
        ])
          for (var d = 1; d <= 9; d++)
            TextPainter(
              textDirection: TextDirection.ltr,
              text: TextSpan(
                text: '$d',
                style: TextStyle(
                  fontSize: _cell * 0.95,
                  height: 1,
                  color: colour,
                  fontWeight: weight,
                ),
              ),
            )..layout(),
      ];
    }
    return _digits;
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size.square(size),
        painter: _MiniPainter(cells, givens, p, _glyphs(p)),
      ),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter(this.cells, this.givens, this.palette, this.digits);
  final Uint8List cells, givens;
  final Palette palette;
  final List<TextPainter> digits;

  @override
  void paint(Canvas canvas, Size size) {
    const c = MiniBoard._cell;
    final paint = Paint()..color = palette.surface;
    canvas.drawRect(Offset.zero & size, paint);
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0) continue;
      final g = digits[givens[i] * 9 + cells[i] - 1];
      g.paint(
        canvas,
        Offset(
          (i % 9 + 0.5) * c - g.width / 2,
          (i ~/ 9 + 0.5) * c - g.height / 2,
        ),
      );
    }
    paint
      ..color = palette.boldLine
      ..strokeWidth = 0.7;
    for (var i = 0; i <= 9; i += 3) {
      canvas
        ..drawLine(Offset(i * c, 0), Offset(i * c, size.height), paint)
        ..drawLine(Offset(0, i * c), Offset(size.width, i * c), paint);
    }
  }

  @override
  bool shouldRepaint(_MiniPainter old) =>
      !identical(cells, old.cells) || !identical(digits, old.digits);
}
