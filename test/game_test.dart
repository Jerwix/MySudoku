import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/bank.dart';
import 'package:sudoku/game.dart';
import 'package:sudoku/store.dart';

import 'support/files_io.dart'
    if (dart.library.js_interop) 'support/files_web.dart';

// To run these in a browser, with results in its console:
// flutter run -d chrome -t test/game_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Bank bank;
  setUpAll(() async {
    final data = await rootBundle.load('assets/puzzles.bin');
    bank = Bank(Uint8List.sublistView(data));
  });
  setUp(clearFiles);
  tearDown(clearFiles);

  test('puzzles decode the same on every platform', () {
    var hash = 0;
    for (var id = 0; id < bank.count; id += 40) {
      final p = bank.load(id);
      for (var i = 0; i < 81; i++) {
        hash = (hash * 31 + p.solution[i] * 2 + p.givens[i]) % 1000003;
      }
    }
    expect(hash, 359231);
  });

  int empty(Game g) => g.cells.indexOf(0);

  test('cell first: place, highlight, erase, undo', () {
    final g = Game(bank.load(0));
    final c = empty(g), d = g.puzzle.solution[c];
    expect(g.tapCell(c), Fx.select);
    expect(g.tapDigit(d), Fx.place);
    expect(g.cells[c], d);
    // The filled cell is no longer a target: other digits only highlight.
    final other = d % 9 + 1;
    expect(g.tapDigit(other), Fx.select);
    expect(g.cells[c], d);
    expect(g.digit, other);
    g.tapCell(c);
    expect(g.digit, d);
    expect(g.erase(), Fx.erase);
    expect(g.cells[c], 0);
    g.undo();
    expect(g.cells[c], d);
    g.undo();
    expect(g.cells[c], 0);
    expect(g.undo(), Fx.none);
  });

  test('digit first: cells are filled or erased, never selected', () {
    final g = Game(bank.load(1))..digitFirst = true;
    final c = empty(g), given = g.puzzle.givens.indexOf(1);
    expect(g.tapCell(c), Fx.none); // no digit chosen yet
    final d = g.puzzle.solution[c];
    g.tapDigit(d);
    expect(g.tapCell(c), Fx.place);
    expect((g.cells[c], g.cell), (d, -1));
    expect(g.tapCell(given), Fx.select);
    expect((g.digit, g.cell), (g.cells[given], -1));

    expect(g.erase(), Fx.select);
    expect((g.erasing, g.digit), (true, 0));
    expect(g.tapCell(given), Fx.none);
    expect(g.tapCell(c), Fx.erase);
    expect(g.tapCell(c), Fx.none); // already empty
    expect((g.cells[c], g.cell), (0, -1));
    g.undo();
    expect((g.cells[c], g.erasing), (d, true));
    g.tapDigit(7); // back to writing
    expect(g.erasing, false);
    g
      ..erase()
      ..erase();
    expect(g.erasing, false);
  });

  test('placing a digit clears peer notes and undo restores them', () {
    final g = Game(bank.load(2))..markAll();
    final before = Uint16List.fromList(g.notes);
    final c = empty(g), d = g.puzzle.solution[c];
    expect(before[c] >> (d - 1) & 1, 1);
    g
      ..tapCell(c)
      ..tapDigit(d);
    for (var k = 0; k < 20; k++) {
      expect(g.notes[peers[c * 20 + k]] >> (d - 1) & 1, 0);
    }
    g.undo();
    expect(g.notes, before);
    g.undo();
    expect(g.notes.every((n) => n == 0), true);
  });

  test('a digit already in the row, column or box cannot be put in', () {
    for (final digitFirst in [false, true]) {
      final g = Game(bank.load(4))..digitFirst = digitFirst;
      Fx put(int c, int d) {
        if (digitFirst) {
          if (g.digit != d) g.tapDigit(d);
          return g.tapCell(c);
        }
        if (g.cell != c) g.tapCell(c);
        return g.tapDigit(d);
      }

      final c = empty(g);
      for (var d = 1; d <= 9; d++) {
        final taken = [
          for (var k = 0; k < 20; k++)
            if (g.cells[peers[c * 20 + k]] == d) peers[c * 20 + k],
        ];
        if (taken.isEmpty) continue;
        expect(put(c, d), Fx.wrong);
        expect((g.cells[c], g.canUndo), (0, false));
        expect(g.clash.toSet(), taken.toSet());
        g.clearClash();
        expect(g.clash, isEmpty);
      }
      while (!g.solved) {
        final e = empty(g);
        expect(put(e, g.puzzle.solution[e]), isNot(Fx.wrong));
      }
    }
  });

  test('a tenth digit is refused even in a game saved with clashes', () {
    // Older versions let any digit in anywhere.
    final p = bank.load(5), start = Game(p);
    final free = [
      for (var i = 0; i < 81; i++)
        if (start.cells[i] == 0) i,
    ];
    final g = Game.replay(
      p,
      Uint32List.fromList([
        for (final c in free.take(9 - start.counts[1])) c | 1 << 7,
      ]),
    );
    expect(g.counts[1], 9);
    g.tapCell(free.last);
    expect(g.tapDigit(1), Fx.wrong);
    expect((g.counts[1], g.cells[free.last]), (9, 0));
    expect(g.clash.length, 9);
  });

  test('check marks errors until the next tap', () {
    final g = Game(bank.load(3));
    expect(g.check(), false);
    // A wrong digit that clashes with nothing on the grid can be put in.
    var c = 0, fx = Fx.none;
    while (fx != Fx.place) {
      while (g.cells[c] != 0) {
        c++;
      }
      g.tapCell(c);
      for (var d = 1; d <= 9 && fx != Fx.place; d++) {
        if (d != g.puzzle.solution[c]) fx = g.tapDigit(d);
      }
      if (fx != Fx.place) c++;
    }
    expect(g.check(), true);
    expect(g.isError(c), true);
    g.tapCell(c);
    expect(g.showErrors, false);
    expect(g.checks, 2);
  });

  test(
    'random play: saved moves rebuild the exact game, undo reaches the start',
    () {
      final r = Random(7);
      for (var n = 0; n < 40; n++) {
        final ops = <int>[];
        final p = bank.load(r.nextInt(bank.count));
        final g = Game(p, log: ops.add);
        for (var i = 0; i < 400; i++) {
          g.digitFirst = r.nextBool();
          switch (r.nextInt(12)) {
            case 0:
              g.undo();
            case 1:
              g.erase();
            case 2:
              g.toggleMarker();
            case 3:
              if (r.nextInt(5) == 0) g.markAll();
            case 4:
              g.check();
            case < 8:
              g.tapDigit(1 + r.nextInt(9));
            default:
              g.tapCell(r.nextInt(81));
          }
          final counts = List.filled(10, 0);
          for (final d in g.cells) {
            if (d != 0) counts[d]++;
          }
          expect(g.counts, counts);
        }
        final again = Game.replay(p, Uint32List.fromList(ops));
        expect(again.cells, g.cells);
        expect(again.notes, g.notes);
        expect(again.filled, g.filled);
        expect(again.checks, g.checks);
        while (again.canUndo) {
          again.undo();
        }
        expect(again.cells, Game(p).cells);
        expect(again.notes.every((x) => x == 0), true);
      }
    },
  );

  test('sessions survive a restart, a torn write, and finish into history', () {
    var s = Store(bank, openFiles());
    var session = s.open(5);
    var g = session.game;
    final c = empty(g);
    g
      ..tapCell(c)
      ..tapDigit(g.puzzle.solution[c]);
    // Already on disk before closing, so a killed app loses nothing.
    int size() => openFiles().read('games/5')!.length;
    expect(size(), 4);
    session.close();
    expect(size(), 4);
    openFiles()
      ..append('games/5', Uint8List.fromList([1, 2])) // half a move
      ..close();

    s = Store(bank, openFiles());
    expect(s.unfinished(), [5]);
    expect(s.pick(1), isNot(5));
    session = s.open(5);
    g = session.game;
    expect(g.cells[c], g.puzzle.solution[c]);
    expect(size(), 4);
    var fx = Fx.none;
    while (!g.solved) {
      final e = empty(g);
      g.tapCell(e);
      fx = g.tapDigit(g.puzzle.solution[e]);
    }
    expect(fx, Fx.solved);
    session.finish();
    expect(s.hasUnfinished, false);

    s = Store(bank, openFiles());
    expect(s.history.length, 1);
    expect(s.history.id(0), 5);
    expect(s.history.isSolved(5), true);
    expect(s.history.isSolved(6), false);
  });

  test('stats: averages, best, streaks', () {
    final h = Store(bank, openFiles()).history;
    final now = DateTime(2026, 3, 30, 12);
    for (final (id, sec, checks, ago) in [
      (0, 100, 0, 0),
      (4, 300, 1, 1),
      (1, 70000, 0, 2),
      (8, 50, 0, 10),
    ]) {
      h.add(id, sec, checks, at: DateTime(2026, 3, 30 - ago, 9));
    }
    final s = h.stats(now: now);
    expect(s.solved, [3, 1, 0, 0]);
    expect(s.average(0), 150);
    expect(s.best[0], 50);
    expect(s.best[1], 65535);
    expect(s.streak, 3);
    expect(s.unaided, 3);
    expect(s.activity.last, 1);
    expect(s.activity[34 - 10], 1);
    expect(h.stats(now: DateTime(2026, 4, 1, 12)).streak, 0);
  });

  test('history keeps thousands of entries intact', () {
    final s = Store(bank, openFiles());
    for (var i = 0; i < 300; i++) {
      s.history.add(i, i, 0);
    }
    final again = Store(bank, openFiles()).history;
    expect(again.length, 300);
    for (var i = 0; i < 300; i++) {
      expect(again.id(i), i);
      expect(s.history.seconds(i), i);
    }
  });

  final colours = [for (var i = 0; i < 10; i++) 0x102030 * (i % 8) + i];
  void save(List<int> bytes) =>
      openFiles().write('settings.bin', Uint8List.fromList(bytes));

  test('version 1 settings, with and without a custom theme, still load', () {
    save([1, 1, 2, 70, 90]);
    var s = Settings(openFiles());
    expect((s.theme, s.digitSize, s.noteSize), (1, 70, 90));
    expect(s.order, [0, 1, 2, 3]);
    save([
      ...[1, 255, 2, 70, 90],
      for (final c in colours) ...[c >> 16, c >> 8 & 255, c & 255],
    ]);
    s = Settings(openFiles());
    expect(s.theme, 4);
    expect(s.custom(4)!.name, 'Custom');
    expect(s.custom(4)!.roles, colours);
    s.save();
    s = Settings(openFiles());
    expect((s.theme, s.order.length), (4, 5));
    expect(s.custom(4)!.roles, colours);
  });

  test('themes: add, rename, arrange, delete', () {
    Settings(openFiles())
      ..addTheme('Pădure 🌲', colours)
      ..addTheme('Second', colours.reversed.toList())
      ..moveTheme(0, 3);
    var s = Settings(openFiles());
    expect(s.order, [4, 0, 1, 5, 2, 3]);
    expect(s.theme, 5);
    expect(s.custom(4)!.name, 'Pădure 🌲');
    expect(s.custom(5)!.roles, colours.reversed.toList());
    s
      ..changeTheme(5, 'Night', colours)
      ..deleteTheme(4);
    s = Settings(openFiles());
    expect(s.order, [0, 1, 5, 2, 3]);
    expect((s.custom(4), s.custom(5)!.name, s.theme), (null, 'Night', 5));
    s.deleteTheme(5);
    expect((s.theme, s.order.length), (0, 4));
    s.deleteTheme(0); // built-in themes stay
    expect(s.order, [0, 1, 2, 3]);
  });

  test('damaged settings never crash', () {
    Settings(openFiles())
      ..addTheme('One', colours)
      ..addTheme('Two', colours);
    final good = openFiles().read('settings.bin')!, r = Random(3);
    for (var n = 0; n < 500; n++) {
      final b = Uint8List.fromList(good.sublist(0, 1 + r.nextInt(good.length)));
      b[r.nextInt(b.length)] = r.nextInt(256);
      save(b);
      final s = Settings(openFiles());
      expect(s.order.toSet().containsAll([0, 1, 2, 3]), true);
      expect(s.order, contains(s.theme));
      expect(s.order.every((id) => id < 4 || s.custom(id) != null), true);
    }
  });

  test('files: order of change, replace, delete', () {
    final f = openFiles();
    expect(f.read('games/1'), null);
    expect(f.list('games'), isEmpty);
    f
      ..write('games/1', Uint8List.fromList([1]))
      ..append('games/2', Uint8List.fromList([2]))
      ..append('games/2', Uint8List.fromList([200, 0]))
      ..close();
    expect(f.read('games/2'), [2, 200, 0]);
    expect(f.list('games').toSet(), {'1', '2'});
    f
      ..write('games/2', Uint8List.fromList([7]))
      ..delete('games/1')
      ..delete('games/9');
    expect(f.read('games/2'), [7]);
    expect(openFiles().list('games'), ['2']);
  });

  test('settings round trip', () {
    Store(bank, openFiles()).settings
      ..theme = 2
      ..noteSize = 70
      ..highlight = Highlight.none
      ..highlight = Highlight.limited
      ..sound = false;
    final s = Store(bank, openFiles()).settings;
    expect((s.theme, s.noteSize, s.sound, s.timer), (2, 70, false, true));
    expect((s.highlight, s.awake), (Highlight.limited, true));
    // Files from before this setting have zeros here.
    save([2, 0, 31, 66, 84, 0]);
    final old = Settings(openFiles());
    expect((old.highlight, old.menuMoves), (Highlight.full, true));
    old.menuMoves = false;
    final now = Settings(openFiles());
    expect((now.highlight, now.menuMoves), (Highlight.full, false));
  });
}
