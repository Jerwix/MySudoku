// Read-only access to assets/puzzles.bin (layout: tools/pack_bank.cpp).
import 'dart:math';
import 'dart:typed_data';

import 'codec.dart';

const difficultyNames = ['Easy', 'Medium', 'Hard', 'Diabolical'];

class Puzzle {
  Puzzle(this.id, this.difficulty, this.rating, this.solution, this.givens);
  final int id, difficulty;

  /// Sukaku Explainer rating x 10.
  final int rating;
  final Uint8List solution, givens;
}

class Bank {
  Bank(this._b) {
    final h = ByteData.sublistView(_b);
    if (h.getUint32(0) != 0x53444B42 || _b[4] != 1 || _b[5] != _size) {
      throw const FormatException('puzzles.bin');
    }
    count = h.getUint32(8, Endian.little);
    for (var d = 0; d < 4; d++) {
      totals[d] = h.getUint32(12 + 4 * d, Endian.little);
    }
  }
  static const _header = 28, _size = 26;
  final Uint8List _b;
  late final int count;
  final totals = Uint32List(4);

  int _at(int id) => _header + id * _size;

  int difficulty(int id) => _b[_at(id) + 19] >> 4;

  int givenCount(int id) {
    var n = 0;
    for (var i = 0; i < 81; i++) {
      if (isGiven(_b, _at(id), i)) n++;
    }
    return n;
  }

  Puzzle load(int id) {
    final at = _at(id);
    var crc = 0;
    for (var i = at; i < at + 25; i++) {
      crc ^= _b[i];
      for (var k = 0; k < 8; k++) {
        crc = (crc & 0x80 != 0 ? crc << 1 ^ 7 : crc << 1) & 255;
      }
    }
    if (crc != _b[at + 25]) throw FormatException('puzzle $id');
    final g = decode(_b, at);
    return Puzzle(id, difficulty(id), _b[at + 24], g.solution, g.givens);
  }

  /// A random puzzle of difficulty [d] that [skip] does not reject, or -1.
  int pick(int d, Random random, bool Function(int id) skip) {
    final start = random.nextInt(count);
    for (var i = 0; i < count; i++) {
      final id = start + i < count ? start + i : start + i - count;
      if (difficulty(id) == d && !skip(id)) return id;
    }
    return -1;
  }
}
