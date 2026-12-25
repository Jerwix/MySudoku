// dart compile exe tools/bench_decode.dart && run from the project folder.
import 'dart:io';

import 'package:sudoku/bank.dart';

void main() {
  final bank = Bank(File('assets/puzzles.bin').readAsBytesSync());
  final each = <int>[];
  final w = Stopwatch()..start();
  for (var id = 0; id < 4000; id++) {
    final t = w.elapsedMicroseconds;
    bank.load(id);
    each.add(w.elapsedMicroseconds - t);
  }
  each.sort();
  // ignore: avoid_print
  print(
    'average ${each.reduce((a, b) => a + b) ~/ 4000} us, worst ${each.last} us',
  );
}
