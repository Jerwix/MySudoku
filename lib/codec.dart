// Dart decoder for the 20-byte format described in sudoku-20-bytes.md.
// The order of every list here is part of the format: never change it.
import 'dart:typed_data';

const _side = 2612736, _corner = 11664;

class DecodedGrid {
  final solution = Uint8List(81);

  /// 1 where the digit is given by the puzzle.
  final givens = Uint8List(81);
}

/// The 56 ways to split three rows, three 9-bit masks packed per entry.
final Int32List _sets56 = () {
  final out = Int32List(56);
  var n = 0;
  for (var a = 0; a < 512; a++) {
    if (a & 7 != 0 || _bits(a) != 3) continue;
    for (var b = 0; b < 512; b++) {
      final c = 511 & ~(a | b);
      if (b & 56 != 0 || a & b != 0 || c & 448 != 0 || _bits(b) != 3) continue;
      out[n++] = a | b << 9 | c << 18;
    }
  }
  return out;
}();

const _orders = [0, 1, 2, 0, 2, 1, 1, 0, 2, 1, 2, 0, 2, 0, 1, 2, 1, 0];
const _transpose = [0, 1, 4, 7, 2, 5, 8, 3, 6, 9];

int _bits(int m) {
  var n = 0;
  for (; m != 0; m &= m - 1) {
    n++;
  }
  return n;
}

/// Whether [cell] is a given, read straight from the packed bytes.
bool isGiven(Uint8List b, int at, int cell) {
  final bit = 80 - cell;
  return b[at + (bit >> 3)] >> (bit & 7) & 1 != 0;
}

/// Decodes the 20 bytes at [at]. The top 4 bits of the last one are ignored.
DecodedGrid decode(Uint8List b, int at) {
  // Above the 81 mask bits sits a 75-bit number: three 25-bit limbs are enough,
  // so the four divisions need no big-number arithmetic. JavaScript numbers are
  // exact to 53 bits but shift only 32, hence the multiplications by 2^25.
  int limb(int bit) {
    var v = 0;
    for (var i = 3; i >= 0; i--) {
      final k = (bit >> 3) + i;
      v = v << 8 | (k < 19 ? b[at + k] : (k == 19 ? b[at + 19] & 15 : 0));
    }
    return v >> (bit & 7) & 0x1FFFFFF;
  }

  var l0 = limb(81), l1 = limb(106), l2 = limb(131);
  int divMod(int d) {
    var r = l2;
    l2 = r ~/ d;
    r = (r - l2 * d) * 0x2000000 + l1;
    l1 = r ~/ d;
    r = (r - l1 * d) * 0x2000000 + l0;
    l0 = r ~/ d;
    return r - l0 * d;
  }

  final d = divMod(_corner), c = divMod(_side), top = divMod(_side);
  var a = l0;
  if (l1 != 0 || l2 != 0 || a >= 362880) throw const FormatException('puzzle');

  final out = DecodedGrid(), g = out.solution;
  for (var i = 0; i < 9; i++) {
    g[i ~/ 3 * 9 + i % 3] = i + 1;
  }
  _sideBoxes(top, (r, i, v) => g[r * 9 + 3 + i] = v);
  _sideBoxes(c, (r, i, v) => g[(3 + i) * 9 + r] = _transpose[v]);
  if (!_Corner(g, d).run(0)) throw const FormatException('puzzle');

  // Undo the renaming: A is the rank of the first box among all 9! orders.
  final digits = Uint8List(9), names = Uint8List(10);
  for (var i = 8; i >= 0; i--) {
    digits[i] = a % (9 - i);
    a ~/= 9 - i;
  }
  var left = 511;
  for (var i = 0; i < 9; i++) {
    var m = left;
    for (var k = digits[i]; k > 0; k--) {
      m &= m - 1;
    }
    m &= -m;
    left ^= m;
    names[i + 1] = m.bitLength;
  }
  for (var i = 0; i < 81; i++) {
    g[i] = names[g[i]];
    if (isGiven(b, at, i)) out.givens[i] = 1;
  }
  return out;
}

void _sideBoxes(int x, void Function(int r, int i, int v) put) {
  final o = Uint8List(6);
  for (var i = 5; i >= 0; i--) {
    o[i] = x % 6;
    x ~/= 6;
  }
  final key = _sets56[x], d = Uint8List(3);
  for (var r = 0; r < 3; r++) {
    final first = key >> (9 * r) & 511;
    for (var h = 0; h < 2; h++) {
      var m = h == 0 ? first : 511 & ~(first | 7 << (3 * r));
      for (var i = 0; i < 3; i++) {
        d[i] = (m & -m).bitLength;
        m &= m - 1;
      }
      final ord = o[2 * r + h] * 3;
      for (var i = 0; i < 3; i++) {
        put(r, 3 * h + i, d[_orders[ord + i]]);
      }
    }
  }
}

/// Finds filling number [skip] of the last four boxes, in the format's order.
///
/// How many ways the bottom two boxes can be filled depends only on which
/// digits each column already holds, so that count is remembered and whole
/// groups of fillings are skipped at once.
class _Corner {
  _Corner(this.g, this.skip) {
    for (var i = 0; i < 6; i++) {
      for (var k = 0; k < 3; k++) {
        row[i] |= 1 << (g[(i + 3) * 9 + k] - 1);
        col[i] |= 1 << (g[k * 9 + i + 3] - 1);
      }
    }
  }
  final Uint8List g;
  int skip;
  final row = Uint16List(6), col = Uint16List(6), box = Uint16List(4);
  final _ways = <int, int>{};

  bool run(int k) {
    if (k == 36) return skip-- == 0;
    if (k == 18) {
      var key = 0;
      // Five columns decide the sixth, and 45 bits stay exact everywhere.
      for (var i = 0; i < 5; i++) {
        key = key * 512 + col[i];
      }
      final n = _ways[key] ??= _count(18);
      if (skip >= n) {
        skip -= n;
        return false;
      }
    }
    final r = k ~/ 6, c = k % 6, b = r ~/ 3 * 2 + c ~/ 3;
    for (var m = 511 & ~(row[r] | col[c] | box[b]); m != 0; m &= m - 1) {
      final bit = m & -m;
      row[r] |= bit;
      col[c] |= bit;
      box[b] |= bit;
      g[(r + 3) * 9 + c + 3] = bit.bitLength;
      if (run(k + 1)) return true;
      row[r] ^= bit;
      col[c] ^= bit;
      box[b] ^= bit;
    }
    return false;
  }

  int _count(int k) {
    if (k == 36) return 1;
    final r = k ~/ 6, c = k % 6, b = r ~/ 3 * 2 + c ~/ 3;
    var n = 0;
    for (var m = 511 & ~(row[r] | col[c] | box[b]); m != 0; m &= m - 1) {
      final bit = m & -m;
      row[r] |= bit;
      col[c] |= bit;
      box[b] |= bit;
      n += _count(k + 1);
      row[r] ^= bit;
      col[c] ^= bit;
      box[b] ^= bit;
    }
    return n;
  }
}
