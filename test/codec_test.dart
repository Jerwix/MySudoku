@TestOn('vm')
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/bank.dart';
import 'package:sudoku/codec.dart';

String text(DecodedGrid g, {bool puzzle = false}) => [
  for (var i = 0; i < 81; i++) puzzle && g.givens[i] == 0 ? 0 : g.solution[i],
].join();

/// Checks every [parts]-th puzzle from [first]; returns the count per difficulty.
List<int> verify(int first, int parts) {
  final bank = Bank(File('assets/puzzles.bin').readAsBytesSync());
  final seen = List.filled(4, 0);
  for (var id = first; id < bank.count; id += parts) {
    final p = bank.load(id);
    seen[p.difficulty]++;
    final row = Uint16List(9), col = Uint16List(9), box = Uint16List(9);
    for (var i = 0; i < 81; i++) {
      final bit = 1 << p.solution[i];
      row[i ~/ 9] |= bit;
      col[i % 9] |= bit;
      box[i ~/ 27 * 3 + i % 9 ~/ 3] |= bit;
    }
    for (var i = 0; i < 9; i++) {
      if (row[i] != 1022 || col[i] != 1022 || box[i] != 1022) {
        throw StateError('puzzle $id');
      }
    }
  }
  return seen;
}

void main() {
  test('the three examples from the guide', () {
    const examples = [
      [
        '1372188A9832A2309C9023B381D26527024AD605',
        '530070000600195000098000060800060003400803001700020006060000280000419005000080079',
        '534678912672195348198342567859761423426853791713924856961537284287419635345286179',
      ],
      [
        '84C40C11C10111253000BD6EFCC2A9F632ED8909',
        '800000000003600000070090200050007000000045700000100030001000068008500010090000400',
        '812753649943682175675491283154237896369845721287169534521974368438526917796318452',
      ],
      [
        '2840918442A402208002BE5FFF9BCA755E690C08',
        '000000010400000000020000000000050407008000300001090000300400200050100000000806000',
        '693784512487512936125963874932651487568247391741398625319475268856129743274836159',
      ],
    ];
    for (final e in examples) {
      final b = Uint8List.fromList([
        for (var i = 0; i < 40; i += 2)
          int.parse(e[0].substring(i, i + 2), radix: 16),
      ]);
      expect(text(decode(b, 0), puzzle: true), e[1]);
      expect(text(decode(b, 0)), e[2]);
    }
  });

  final bank = Bank(File('assets/puzzles.bin').readAsBytesSync());

  test('matches the C++ encoder', () {
    for (final line in File('test/fixtures/sample.txt').readAsLinesSync()) {
      final f = line.split(' ');
      final p = bank.load(int.parse(f[0]));
      expect(p.difficulty, int.parse(f[1]));
      expect(p.rating, int.parse(f[2]));
      expect(p.solution.join(), f[4]);
      expect(
        [for (var i = 0; i < 81; i++) p.givens[i] * p.solution[i]].join(),
        f[3],
      );
    }
  });

  test('all 40,000 puzzles decode to valid grids', () async {
    expect(bank.count, 40000);
    const parts = 8;
    final seen = await Future.wait([
      for (var k = 0; k < parts; k++) Isolate.run(() => verify(k, parts)),
    ]);
    for (var d = 0; d < 4; d++) {
      expect(seen.fold(0, (n, s) => n + s[d]), bank.totals[d]);
    }
  });

  test('pick respects difficulty and skip', () {
    final r = Random(1);
    for (var d = 0; d < 4; d++) {
      final id = bank.pick(d, r, (id) => id < 39990);
      expect(bank.difficulty(id), d);
      expect(id, greaterThanOrEqualTo(39990));
    }
    expect(bank.pick(0, r, (_) => true), -1);
  });

  test('a damaged puzzle is detected', () {
    final b = File('assets/puzzles.bin').readAsBytesSync();
    b[28 + 7] ^= 4;
    expect(() => Bank(b).load(0), throwsFormatException);
  });
}
