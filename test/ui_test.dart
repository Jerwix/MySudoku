@TestOn('vm')
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/bank.dart';
import 'package:sudoku/game.dart';
import 'package:sudoku/main.dart';
import 'package:sudoku/platform/platform_io.dart';
import 'package:sudoku/store.dart';
import 'package:sudoku/ui/board.dart';
import 'package:sudoku/ui/menu_art.dart';
import 'package:sudoku/ui/mini_board.dart';
import 'package:sudoku/ui/palette.dart';

void main() {
  final bank = Bank(File('assets/puzzles.bin').readAsBytesSync());
  late Directory dir;
  // The default test font is far wider than the real one.
  setUpAll(() async {
    final font = File('assets/web/Roboto-Medium.ttf').readAsBytesSync();
    await (FontLoader(
      'Roboto',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
  });
  setUp(() {
    dir = Directory.systemTemp.createTempSync('sudoku');
    store = Store(bank, IoFiles(dir.path));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> start(WidgetTester t) async {
    // Galaxy S23: 1080 x 2340 at 3x.
    t.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 90, bottom: 72);
    addTearDown(t.view.reset);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('sudoku'),
      (_) async => null,
    );
    await t.pumpWidget(const App());
  }

  // The menu board never stops, so pumpAndSettle cannot be used.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await settle(t);
  }

  Future<void> tapCell(WidgetTester t, int i) async {
    final r = t.getRect(
      find
          .descendant(
            of: find.byType(Board),
            matching: find.byType(CustomPaint),
          )
          .last,
    );
    final c = r.width / 9;
    await t.tapAt(r.topLeft + Offset((i % 9 + 0.5) * c, (i ~/ 9 + 0.5) * c));
    await t.pump();
  }

  testWidgets('play, leave, continue, solve, see it in history and profile', (
    t,
  ) async {
    await start(t);
    expect(find.text('Continue'), findsNothing);
    await tap(t, find.text('Play'));
    await tap(t, find.text('Hard'));
    var game = t.widget<Board>(find.byType(Board)).game;
    expect(game.puzzle.difficulty, 2);
    // The grid uses the full width of the phone (360 minus the margins).
    expect(t.getSize(find.byType(Board)).width, 344);

    final first = game.cells.indexOf(0);
    await tapCell(t, first);
    await tap(t, find.byKey(ValueKey(game.puzzle.solution[first])));
    expect(game.cells[first], game.puzzle.solution[first]);
    await tap(t, find.text('Check'));
    expect(find.text('No mistakes'), findsOneWidget);

    await tap(t, find.byTooltip('Back to menu'));
    await tap(t, find.text('Continue later'));
    await tap(t, find.text('Continue'));
    final mini = t.widget<MiniBoard>(find.byType(MiniBoard));
    expect(mini.cells, game.cells); // shows the digit put in above
    await tap(t, find.text('Hard'));
    game = t.widget<Board>(find.byType(Board)).game;
    expect(game.cells[first], game.puzzle.solution[first]);

    for (var i = 0; i < 81; i++) {
      if (game.cells[i] == 0) {
        await tapCell(t, i);
        game.tapDigit(game.puzzle.solution[i]);
        if (game.filled == 80) break;
      }
    }
    final last = game.cells.indexOf(0);
    await tapCell(t, last);
    await tap(t, find.byKey(ValueKey(game.puzzle.solution[last])));
    expect(find.text('Solved!'), findsOneWidget);
    await tap(t, find.text('Menu'));
    expect(store.history.length, 1);
    expect(store.hasUnfinished, false);

    if (find.text('History').evaluate().isEmpty) await t.pageBack();
    await settle(t);
    await tap(t, find.text('History'));
    expect(
      t.widget<MiniBoard>(find.byType(MiniBoard)).cells,
      game.puzzle.solution,
    );
    // The filter starts on All; Easy has nothing, Hard has the solved one.
    await tap(t, find.text('All'));
    await tap(t, find.text('Easy').last);
    expect(find.text('No Easy puzzles solved yet.'), findsOneWidget);
    await tap(t, find.byType(DropdownButton<int>));
    await tap(t, find.text('Hard').last);
    await tap(t, find.widgetWithText(ListTile, 'Hard'));
    expect(find.text('Play again'), findsOneWidget);
    await t.pageBack();
    await settle(t);
    await t.pageBack();
    await settle(t);
    await tap(t, find.byTooltip('Profile'));
    expect(find.text('solved'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the menu grid solves itself and moves on to another', (t) async {
    await start(t);
    Game shown() => t.widget<Board>(find.byType(Board)).game;
    final first = shown();
    for (var i = 0; i < 90 && identical(shown(), first); i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(identical(shown(), first), false);
    await settle(t);
    // Covered by another page, it stops working.
    await tap(t, find.text('Settings'));
    await settle(t);
    final menu = t
        .widget<Board>(
          find.descendant(
            of: find.byType(SelfSolvingBoard, skipOffstage: false),
            matching: find.byType(Board, skipOffstage: false),
            skipOffstage: false,
          ),
        )
        .game;
    final filled = menu.filled;
    await t.pump(const Duration(seconds: 2));
    expect(menu.filled, filled);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('settings opened from a game apply to it at once', (t) async {
    await start(t);
    await tap(t, find.text('Play'));
    await tap(t, find.text('Easy'));
    final game = t.widget<Board>(find.byType(Board)).game;
    await tapCell(t, game.cells.indexOf(0));
    expect(game.cell, isNot(-1));

    await tap(t, find.byTooltip('Settings'));
    await tap(t, find.text('Dark'));
    await t.ensureVisible(find.text('Number first'));
    await tap(t, find.text('Number first'));
    await t.ensureVisible(find.text('Show timer'));
    await tap(t, find.text('Show timer'));
    await t.pageBack();
    await settle(t);

    final board = t.widget<Board>(find.byType(Board));
    expect(identical(board.game, game), true);
    expect((game.digitFirst, game.cell), (true, -1));
    expect(find.text('0:00'), findsNothing);
    expect(
      Palette.of(t.element(find.byType(Board))).background,
      Palette.all[1].background,
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('highlight: full, limited or none', (t) async {
    await start(t);
    await tap(t, find.text('Play'));
    await tap(t, find.text('Easy'));
    final board = find.byType(Board), game = t.widget<Board>(board).game;
    final digit = game.cells.firstWhere((d) => d != 0);
    await tapCell(t, game.cells.indexOf(digit));
    expect(game.digit, digit);

    // How many cells have each fill, read from the painted corners.
    Future<(int, int)> lit() async {
      final box = t.renderObject<RenderRepaintBoundary>(
        find.descendant(of: board, matching: find.byType(RepaintBoundary)).last,
      );
      final data = await t.runAsync(() async {
        final image = await box.toImage();
        return (image.width, (await image.toByteData())!);
      });
      final (w, bytes) = data!;
      final p = Palette.of(t.element(board));
      var same = 0, seen = 0;
      for (var i = 0; i < 81; i++) {
        final x = ((i % 9 + 0.1) * w / 9).round();
        final y = ((i ~/ 9 + 0.1) * w / 9).round();
        final rgb = bytes.getUint32((y * w + x) * 4) >> 8;
        if (rgb == p.same.toARGB32() & 0xFFFFFF) same++;
        if (rgb == p.seen.toARGB32() & 0xFFFFFF) seen++;
      }
      return (same, seen);
    }

    final many = game.cells.where((d) => d == digit).length;
    final (same, seen) = await lit();
    expect(same, many);
    expect(seen, greaterThan(many * 8));
    for (final (name, expected) in [('Limited', (many, 0)), ('None', (0, 0))]) {
      await tap(t, find.byTooltip('Settings'));
      await t.ensureVisible(find.text(name));
      await tap(t, find.text(name));
      await t.pageBack();
      await settle(t);
      expect(await lit(), expected, reason: name);
      expect(game.digit, digit); // still chosen
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the small grid in settings follows every choice', (t) async {
    await start(t);
    await tap(t, find.text('Settings'));
    Board board() => t.widget<Board>(find.byType(Board));
    final digits = board().digitSize, notes = board().noteSize;
    await t.drag(find.byType(Slider).first, const Offset(60, 0));
    await t.pump();
    expect(board().digitSize, greaterThan(digits));
    await t.drag(find.byType(Slider).last, const Offset(-60, 0));
    await t.pump();
    expect(board().noteSize, lessThan(notes));
    for (final (name, h) in [
      ('None', Highlight.none),
      ('Limited', Highlight.limited),
      ('Full', Highlight.full),
    ]) {
      await t.ensureVisible(find.text(name));
      await tap(t, find.text(name));
      expect(board().highlight, h);
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('taps in the tutorial stay visible with less motion', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(t);
    await tap(t, find.byTooltip('How to play'));
    await tap(t, find.text('Next')); // Digits: taps a cell
    final ring = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_Finger',
    );
    for (var i = 0; i < 30 && ring.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    double width() => t
        .getSize(find.descendant(of: ring, matching: find.byType(Container)))
        .width;
    final first = width();
    await t.pump(const Duration(milliseconds: 200));
    final then = width();
    expect(then, lessThan(first));
    await t.pump(const Duration(milliseconds: 200));
    expect(width(), lessThan(then)); // still closing in, not skipped
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the menu moves unless the player turns it off', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(t);
    Game game() => t
        .widget<Board>(
          find.descendant(
            of: find.byType(SelfSolvingBoard),
            matching: find.byType(Board),
          ),
        )
        .game;
    double seen() => t
        .widget<FadeTransition>(
          find.descendant(
            of: find.byType(SelfSolvingBoard),
            matching: find.byType(FadeTransition),
          ),
        )
        .opacity
        .value;
    // It solves the grid, fades out at the usual speed, and starts another.
    final first = game(), filled = first.filled;
    await t.pump(const Duration(seconds: 1));
    expect(first.filled, greaterThan(filled));
    for (var i = 0; i < 200 && seen() == 0.8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(first.solved, true);
    await t.pump(const Duration(milliseconds: 200));
    expect(seen(), inExclusiveRange(0, 0.8));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(identical(game(), first), false);
    expect(seen(), 0.8);

    Future<void> turn() async {
      await tap(t, find.text('Settings'));
      await t.ensureVisible(find.text('Menu animation'));
      await tap(t, find.text('Menu animation'));
      await t.pageBack();
      await settle(t);
    }

    await turn();
    final still = game().filled;
    await t.pump(const Duration(seconds: 2));
    expect(game().filled, still);
    await turn();
    await t.pump(const Duration(seconds: 1));
    expect(game().filled, greaterThan(still));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('wide screens put the controls beside the grid', (t) async {
    await start(t);
    t.view.devicePixelRatio = 1;
    t.view.padding = FakeViewPadding.zero;
    // A laptop, a large screen, a squarish window, a phone on its side.
    for (final size in const [
      Size(1366, 650),
      Size(2560, 1300),
      Size(900, 1000),
      Size(844, 340),
    ]) {
      t.view.physicalSize = size;
      await settle(t);
      final menu = t.getRect(find.byType(Board));
      final play = t.getRect(find.widgetWithText(FilledButton, 'Play'));
      expect(play.left, greaterThan(menu.right));
      expect(menu.center.dy, closeTo(size.height / 2, 1));
      await tap(t, find.text('Play'));
      await tap(t, find.text('Easy'));
      final grid = t.getRect(find.byType(Board));
      expect(grid.width, grid.height);
      expect(grid.center.dy, closeTo(size.height / 2, 1));
      // As large as the window allows.
      expect(grid.width, greaterThan(min(size.height, size.width * 0.6) * 0.9));
      for (final f in [
        find.byTooltip('Settings'),
        find.text('Check'),
        for (var d = 1; d <= 9; d++) find.byKey(ValueKey(d)),
      ]) {
        final r = t.getRect(f);
        expect(r.left, greaterThan(grid.right));
        expect(r.right, lessThan(grid.right + max(360, grid.width * 0.65)));
        expect(r.top >= 0 && r.bottom <= size.height, true);
      }
      await tap(t, find.byTooltip('Back to menu'));
      await tap(t, find.text('Quit puzzle'));
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the menu shows the version from pubspec.yaml', (t) async {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version: '));
    await start(t);
    expect(find.text('v${line.substring(9).split('+').first}'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the tutorial shows every button and saves nothing', (t) async {
    await start(t);
    Rect bubble() => t.getRect(
      find
          .ancestor(
            of: find.text('Quit tutorial'),
            matching: find.byType(Material),
          )
          .at(1),
    );
    List<Rect> lit() => [
      for (final c in t.widgetList<CustomPaint>(find.byType(CustomPaint)))
        if ('${c.painter.runtimeType}' == '_Dim')
          ...(c.painter as dynamic).lit as List<Rect>,
    ];
    Future<int> walk(Size size) async {
      await tap(t, find.byTooltip('How to play'));
      final seen = <String>[];
      while (true) {
        final box = bubble(), spots = lit();
        expect(
          Rect.fromLTRB(0, 0, size.width, size.height).contains(box.topLeft),
          true,
        );
        expect(box.bottom <= size.height && box.right <= size.width, true);
        expect(spots, isNotEmpty);
        seen.add('${spots.first} ${box.height}');
        final spot = spots.first;
        expect(spot.top >= -1 && spot.bottom <= size.height + 1, true);
        // The text never covers the parts it is about.
        expect(
          spots.any(box.overlaps),
          false,
          reason: '$size, step ${seen.length}',
        );
        // The demo plays; what it shows has to happen.
        Game demo() => t.widget<Board>(find.byType(Board)).game;
        bool shown() => switch (seen.length) {
          2 => demo().canUndo,
          4 => demo().clash.isNotEmpty && !demo().canUndo,
          5 => demo().marker && demo().notes.any((n) => n != 0),
          9 => demo().showErrors,
          _ => true,
        };
        for (var i = 0; i < 60 && !shown(); i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(shown(), true, reason: 'step ${seen.length}');
        if (find.text('Done').evaluate().isNotEmpty) break;
        await tap(t, find.text('Next'));
      }
      await tap(t, find.text('Back'));
      await tap(t, find.text('Next'));
      await tap(t, find.text('Done'));
      expect(find.text('Play'), findsOneWidget);
      return seen.length;
    }

    expect(await walk(const Size(360, 780)), 21);
    t.view
      ..physicalSize = const Size(968, 620)
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding.zero;
    await settle(t);
    expect(await walk(const Size(968, 620)), 21);

    await tap(t, find.byTooltip('How to play'));
    await tap(t, find.text('Quit tutorial'));
    expect(find.text('Play'), findsOneWidget);
    expect((store.hasUnfinished, store.history.length), (false, 0));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the marker button says whether it is on', (t) async {
    await start(t);
    await tap(t, find.text('Play'));
    await tap(t, find.text('Easy'));
    await tap(t, find.text('Marker Off'));
    expect(find.text('Marker Off'), findsNothing);
    await tap(t, find.text('Marker On'));
    expect(find.text('Marker Off'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('quit puzzle removes it', (t) async {
    await start(t);
    await tap(t, find.text('Play'));
    await tap(t, find.text('Easy'));
    await tap(t, find.byTooltip('Back to menu'));
    await tap(t, find.text('Quit puzzle'));
    expect(store.hasUnfinished, false);
    expect(find.text('Continue'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('every palette and setting', (t) async {
    await start(t);
    await tap(t, find.text('Settings'));
    for (final (i, name) in ['Light', 'Dark', 'Black', 'Paper'].indexed) {
      await tap(t, find.text(name));
      expect(store.settings.theme, i);
    }
    // A new theme starts as a copy of the one in use (Paper).
    await tap(t, find.text('More'));
    await tap(t, find.text('New theme'));
    await t.enterText(find.byType(TextField), 'Forest');
    await tap(t, find.text('Your digits'));
    await t.drag(find.byType(Slider).first, const Offset(60, 0));
    await settle(t);
    await tap(t, find.text('Done'));
    expect(store.settings.order.length, 4); // nothing kept yet
    await tap(t, find.text('Save'));
    expect(store.settings.theme, 4);
    expect(store.settings.custom(4)!.name, 'Forest');
    final roles = store.settings.custom(4)!.roles, paper = Palette.all[3].roles;
    expect(roles[3], isNot(paper[3]));
    expect([...roles]..[3] = 0, [...paper]..[3] = 0);

    // Leaving with changes asks; Discard keeps the old theme.
    await tap(t, find.byTooltip('Edit Forest'));
    await t.enterText(find.byType(TextField), 'Desert');
    await t.pageBack();
    await settle(t);
    await tap(t, find.text('Discard'));
    expect(store.settings.custom(4)!.name, 'Forest');

    // Drag it from first to fourth place.
    final handles = find.byIcon(Icons.drag_handle);
    final drag = await t.startGesture(t.getCenter(handles.first));
    for (var i = 0; i < 23; i++) {
      await drag.moveBy(const Offset(0, 10));
      await t.pump(const Duration(milliseconds: 20));
    }
    await drag.up();
    await settle(t);
    expect(store.settings.order, [0, 1, 2, 4, 3]);
    await t.pageBack();
    await settle(t);
    expect(find.text('Forest'), findsOneWidget);
    expect(find.text('Paper'), findsNothing);
    await tap(t, find.text('More'));
    await tap(t, find.byTooltip('Delete Forest'));
    await tap(t, find.text('Delete'));
    expect(store.settings.order, [0, 1, 2, 3]);
    await t.pageBack();
    await settle(t);
    await tap(t, find.text('Number first'));
    expect(store.settings.digitFirst, true);
    await t.pumpWidget(const SizedBox());
  });
}
