// One game: rules, selection, undo, and the 4-byte moves it is saved as.
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'bank.dart';

/// Row, column and box neighbours: 20 per cell.
final Uint8List peers = () {
  final out = Uint8List(81 * 20);
  var n = 0;
  for (var a = 0; a < 81; a++) {
    for (var b = 0; b < 81; b++) {
      if (a != b && sees(a, b)) out[n++] = b;
    }
  }
  return out;
}();

int boxOf(int c) => c ~/ 27 * 3 + c % 9 ~/ 3;
bool sees(int a, int b) =>
    a ~/ 9 == b ~/ 9 || a % 9 == b % 9 || boxOf(a) == boxOf(b);

/// What a tap did, so the screen can pick a sound and a message.
enum Fx { none, select, place, note, erase, undo, wrong, solved }

/// A move is a u32: cell 0-6, digit 7-10, kind 11-13, seconds played 14-31.
/// Kinds are part of the save format: only add new ones at the end.
abstract final class Op {
  static const set = 0, note = 1, erase = 2, markAll = 3, undo = 4;
  static const check = 5, time = 6;
  static const maxSeconds = (1 << 18) - 1;
}

class Game extends ChangeNotifier {
  Game(this.puzzle, {this.log}) {
    for (var i = 0; i < 81; i++) {
      if (puzzle.givens[i] != 0) _put(i, puzzle.solution[i]);
    }
  }

  /// Rebuilds a game from its saved moves.
  factory Game.replay(Puzzle p, Uint32List ops, {void Function(int)? log}) {
    final g = Game(p, log: log);
    for (final op in ops) {
      final cell = op & 127;
      if (cell < 81) g._apply(op >> 11 & 7, cell, op >> 7 & 15);
      g._base = op >> 14;
    }
    return g;
  }

  /// The finished grid, for history.
  factory Game.finished(Puzzle p) {
    final g = Game(p);
    for (var i = 0; i < 81; i++) {
      g._put(i, p.solution[i]);
    }
    return g;
  }

  final Puzzle puzzle;

  /// Receives every move, already packed, to be appended to the save file.
  final void Function(int op)? log;

  final cells = Uint8List(81);
  final notes = Uint16List(81);

  /// How many of each digit are on the grid; index 0 is unused.
  final counts = Uint8List(10);
  int filled = 0, checks = 0, _right = 0;

  int cell = -1, digit = 0;
  bool marker = false, digitFirst = false, showErrors = false;

  bool get solved => _right == 81;
  bool get canUndo => _undoCount > 0;
  bool isError(int i) => cells[i] != 0 && cells[i] != puzzle.solution[i];

  // ---- clock ----
  final _watch = Stopwatch();
  int _base = 0;
  int get seconds {
    final s = _base + _watch.elapsed.inSeconds;
    return s < Op.maxSeconds ? s : Op.maxSeconds;
  }

  void resume() {
    if (!solved) _watch.start();
  }

  void pause() {
    if (!_watch.isRunning) return;
    _watch.stop();
    _write(Op.time, 0, 0);
  }

  void _write(int kind, int c, int d) =>
      log?.call(c | d << 7 | kind << 11 | seconds << 14);

  // ---- taps ----
  Fx tapCell(int i) {
    showErrors = false;
    var fx = Fx.select;
    if (cells[i] != 0) {
      digit = cells[i];
      cell = i;
    } else if (digitFirst && digit != 0) {
      cell = i;
      fx = _enter();
    } else {
      cell = cell == i ? -1 : i;
    }
    notifyListeners();
    return fx;
  }

  Fx tapDigit(int d) {
    showErrors = false;
    var fx = Fx.select;
    if (!digitFirst && cell >= 0 && cells[cell] == 0) {
      digit = d;
      fx = _enter();
    } else {
      digit = digit == d ? 0 : d;
    }
    notifyListeners();
    return fx;
  }

  Fx _enter() {
    _do(marker ? Op.note : Op.set, cell, digit);
    if (marker) return Fx.note;
    if (solved) {
      _watch.stop();
      return Fx.solved;
    }
    return filled == 81 ? Fx.wrong : Fx.place;
  }

  void toggleMarker() {
    showErrors = false;
    marker = !marker;
    notifyListeners();
  }

  Fx markAll() => _action(filled < 81, Op.markAll, 0, Fx.note);
  Fx undo() => _action(canUndo, Op.undo, 0, Fx.undo);
  Fx erase() => _action(
    cell >= 0 && puzzle.givens[cell] == 0 && cells[cell] | notes[cell] != 0,
    Op.erase,
    cell,
    Fx.erase,
  );

  Fx _action(bool allowed, int kind, int c, Fx fx) {
    showErrors = false;
    if (allowed) _do(kind, c, 0);
    notifyListeners();
    return allowed ? fx : Fx.none;
  }

  /// Marks the wrong digits until the next tap; false if there are none.
  bool check() {
    _do(Op.check, 0, 0);
    showErrors = _right != filled;
    notifyListeners();
    return showErrors;
  }

  void _do(int kind, int c, int d) {
    _apply(kind, c, d);
    _write(kind, c, d);
  }

  // ---- state changes, shared by play and replay ----
  void _apply(int kind, int c, int d) {
    switch (kind) {
      case Op.set:
        if (puzzle.givens[c] != 0 || d < 1 || d > 9) return;
        final old = cells[c], oldNotes = notes[c], bit = 1 << (d - 1);
        var hit = 0;
        for (var k = 0; k < 20; k++) {
          final p = peers[c * 20 + k];
          if (notes[p] & bit != 0) {
            notes[p] ^= bit;
            hit |= 1 << k;
          }
        }
        notes[c] = 0;
        _put(c, d);
        _push(c | old << 7 | d << 11 | oldNotes << 15 | hit << 24);
      case Op.note:
        if (cells[c] != 0 || d < 1 || d > 9) return;
        _push(c | notes[c] << 15);
        notes[c] ^= 1 << (d - 1);
      case Op.erase:
        if (puzzle.givens[c] != 0) return;
        _push(c | cells[c] << 7 | notes[c] << 15);
        notes[c] = 0;
        _put(c, 0);
      case Op.markAll:
        _snapshots.add(Uint16List.fromList(notes));
        _push(_snapshotFlag);
        _fillNotes();
      case Op.undo:
        _undo();
      case Op.check:
        checks++;
    }
  }

  void _put(int c, int d) {
    final old = cells[c], right = puzzle.solution[c];
    if (old != 0) {
      counts[old]--;
      filled--;
      if (old == right) _right--;
    }
    if (d != 0) {
      counts[d]++;
      filled++;
      if (d == right) _right++;
    }
    cells[c] = d;
  }

  void _fillNotes() {
    final row = Uint16List(9), col = Uint16List(9), box = Uint16List(9);
    for (var i = 0; i < 81; i++) {
      if (cells[i] == 0) continue;
      final bit = 1 << (cells[i] - 1);
      row[i ~/ 9] |= bit;
      col[i % 9] |= bit;
      box[boxOf(i)] |= bit;
    }
    for (var i = 0; i < 81; i++) {
      notes[i] = cells[i] != 0
          ? 0
          : 511 & ~(row[i ~/ 9] | col[i % 9] | box[boxOf(i)]);
    }
  }

  // Undo entries are single ints: cell 0-6, old digit 7-10, new digit 11-14,
  // old notes 15-23, which of the 20 peers lost a note 24-43, snapshot flag 44.
  static const _snapshotFlag = 1 << 44;
  var _undos = Int64List(64);
  int _undoCount = 0;
  final _snapshots = <Uint16List>[];

  void _push(int e) {
    if (_undoCount == _undos.length) {
      _undos = Int64List(_undoCount * 2)..setAll(0, _undos);
    }
    _undos[_undoCount++] = e;
  }

  void _undo() {
    if (_undoCount == 0) return;
    final e = _undos[--_undoCount];
    if (e & _snapshotFlag != 0) {
      notes.setAll(0, _snapshots.removeLast());
      return;
    }
    final c = e & 127, d = e >> 11 & 15;
    _put(c, e >> 7 & 15);
    notes[c] = e >> 15 & 511;
    if (d == 0) return;
    for (var k = 0; k < 20; k++) {
      if (e >> (24 + k) & 1 != 0) notes[peers[c * 20 + k]] |= 1 << (d - 1);
    }
  }
}
