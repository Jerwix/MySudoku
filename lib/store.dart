// Everything kept on the phone, as small binary files.
//   history.bin   12 bytes per solved game, append-only
//   games/<id>    4 bytes per move, one file per unfinished game
//   settings.bin  about 10 bytes, plus about 40 per theme the player made
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'bank.dart';
import 'game.dart';

late Store store;

class Store {
  Store(this.bank, this.dir)
    : history = History(File('$dir/history.bin'), bank),
      settings = Settings(File('$dir/settings.bin')),
      _games = Directory('$dir/games')..createSync(recursive: true);

  final Bank bank;
  final String dir;
  final History history;
  final Settings settings;
  final Directory _games;

  File _file(int id) => File('${_games.path}/$id');

  /// Unfinished games, last played first.
  List<int> unfinished() {
    final found = <(int, DateTime)>[];
    for (final f in _games.listSync()) {
      final id = int.tryParse(f.uri.pathSegments.last);
      if (id != null && id < bank.count) found.add((id, f.statSync().modified));
    }
    found.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final f in found) f.$1];
  }

  bool get hasUnfinished => _games.listSync().isNotEmpty;

  /// A random unsolved puzzle; once all are solved, any that is not in play.
  int pick(int difficulty) {
    final busy = unfinished().toSet(), random = Random();
    final id = bank.pick(
      difficulty,
      random,
      (id) => history.isSolved(id) || busy.contains(id),
    );
    return id >= 0 ? id : bank.pick(difficulty, random, busy.contains);
  }

  Uint32List _ops(int id) {
    final f = _file(id);
    if (!f.existsSync()) return Uint32List(0);
    final b = f.readAsBytesSync(); // a cut-off last move is ignored
    return b.buffer.asUint32List(b.offsetInBytes, b.length >> 2);
  }

  /// A read-only look at an unfinished game.
  Game peek(int id) => Game.replay(bank.load(id), _ops(id));

  Session open(int id) {
    final ops = _ops(id);
    final file = _file(id).openSync(mode: FileMode.append);
    file.truncateSync(ops.length * 4);
    file.setPositionSync(ops.length * 4);
    return Session._(this, file, bank.load(id), ops);
  }

  void delete(int id) {
    final f = _file(id);
    if (f.existsSync()) f.deleteSync();
  }
}

/// An open game and its save file.
class Session {
  Session._(this._store, this._file, Puzzle p, Uint32List ops) {
    game = Game.replay(p, ops, log: _append);
  }
  final Store _store;
  final RandomAccessFile _file;
  final _buffer = Uint32List(1);
  late final Game game;
  bool _open = true;

  void _append(int op) {
    if (!_open) return;
    _buffer[0] = op;
    _file.writeFromSync(_buffer.buffer.asUint8List());
  }

  void close() {
    if (!_open) return;
    game.pause();
    _open = false;
    _file.closeSync();
  }

  void quit() {
    close();
    _store.delete(game.puzzle.id);
  }

  void finish() {
    _store.history.add(game.puzzle.id, game.seconds, game.checks);
    quit();
  }
}

/// Record: id u32, finished at u32 (unix seconds), duration u16, checks u8,
/// hints u8 (0 until hints exist).
class History {
  History(this._file, this._bank)
    : _solved = Uint8List((_bank.count + 7) >> 3) {
    if (_file.existsSync()) {
      final b = _file.readAsBytesSync();
      length = b.length ~/ size;
      if (b.length % size != 0) {
        _file.openSync(mode: FileMode.append)
          ..truncateSync(length * size)
          ..closeSync();
      }
      _data = ByteData.sublistView(b);
      for (var i = 0; i < length; i++) {
        _mark(id(i));
      }
    }
  }
  static const size = 12;
  final File _file;
  final Bank _bank;
  final Uint8List _solved;
  var _data = ByteData(0);
  int length = 0;

  int id(int i) => _data.getUint32(i * size, Endian.little);
  int finishedAt(int i) => _data.getUint32(i * size + 4, Endian.little);
  int seconds(int i) => _data.getUint16(i * size + 8, Endian.little);
  int checks(int i) => _data.getUint8(i * size + 10);
  int difficulty(int i) => _bank.difficulty(id(i));

  void _mark(int id) {
    if (id < _bank.count) _solved[id >> 3] |= 1 << (id & 7);
  }

  bool isSolved(int id) => _solved[id >> 3] >> (id & 7) & 1 != 0;

  void add(int id, int seconds, int checks, {DateTime? at}) {
    final r = ByteData(size)
      ..setUint32(0, id, Endian.little)
      ..setUint32(
        4,
        (at ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000,
        Endian.little,
      )
      ..setUint16(8, min(seconds, 65535), Endian.little)
      ..setUint8(10, min(checks, 255));
    _file.writeAsBytesSync(
      r.buffer.asUint8List(),
      mode: FileMode.append,
      flush: true,
    );
    final end = length * size;
    if (end + size > _data.lengthInBytes) {
      final grown = Uint8List(max(end * 2, 32 * size))
        ..setAll(0, Uint8List.sublistView(_data, 0, end));
      _data = ByteData.sublistView(grown);
    }
    Uint8List.sublistView(_data).setAll(end, r.buffer.asUint8List());
    length++;
    _mark(id);
  }

  Stats stats({DateTime? now}) => Stats(this, now ?? DateTime.now());
}

int _day(DateTime t) =>
    DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000;

/// Computed from history in one pass, so there is nothing extra to store.
class Stats {
  Stats(History h, DateTime now) {
    final days = <int>{}, today = _day(now);
    // Last cell of the calendar is today.
    for (var i = 0; i < h.length; i++) {
      final d = h.difficulty(i), s = h.seconds(i);
      solved[d]++;
      seconds[d] += s;
      if (best[d] == 0 || s < best[d]) best[d] = s;
      if (h.checks(i) == 0) unaided++;
      final day = _day(
        DateTime.fromMillisecondsSinceEpoch(h.finishedAt(i) * 1000),
      );
      days.add(day);
      final ago = today - day;
      if (ago >= 0 && ago < activity.length) {
        activity[activity.length - 1 - ago]++;
      }
    }
    total = h.length;
    // A streak survives until a whole day is missed.
    var d = days.contains(today) ? today : today - 1;
    for (; days.contains(d); d--) {
      streak++;
    }
    var run = 0, last = -2;
    for (final day in days.toList()..sort()) {
      run = day == last + 1 ? run + 1 : 1;
      last = day;
      if (run > bestStreak) bestStreak = run;
    }
  }
  final solved = List.filled(4, 0);
  final seconds = List.filled(4, 0);
  final best = List.filled(4, 0);
  final activity = List.filled(35, 0);
  int total = 0, unaided = 0, streak = 0, bestStreak = 0;

  int average(int d) => solved[d] == 0 ? 0 : seconds[d] ~/ solved[d];
}

/// A theme the player made: RGB per role, in the order of Palette.roleNames.
@immutable
class CustomTheme {
  const CustomTheme(this.id, this.name, this.roles);
  static const roleCount = 10, maxName = 20;
  final int id;
  final String name;
  final List<int> roles;
}

/// settings.bin: version u8 (2), theme id u8, flags u8, digit size u8, note
/// size u8, number of themes u8, their ids in the player's order; then for
/// each custom theme: id u8, 10 x RGB, name length u8, name in UTF-8.
/// Ids 0-3 are the built-in themes.
class Settings extends ChangeNotifier {
  Settings(this._file) {
    if (!_file.existsSync()) return;
    final b = _file.readAsBytesSync();
    if (b.length < 5 || b[0] < 1 || b[0] > 2) return;
    _theme = b[1];
    _flags = b[2];
    digitSize = b[3].clamp(minDigit, maxDigit);
    noteSize = b[4].clamp(minNote, maxNote);
    if (b[0] == 1) {
      _readVersion1(b);
    } else {
      _readThemes(b);
    }
    // Whatever the file said, every theme is listed exactly once.
    final known = {for (var i = 0; i < builtIn; i++) i, ..._custom.keys};
    _order = {..._order.where(known.contains), ...known}.toList();
    if (!known.contains(_theme)) _theme = 0;
  }

  static List<int> _roles(Uint8List b, int at) => [
    for (var i = at; i < at + 3 * CustomTheme.roleCount; i += 3)
      b[i] << 16 | b[i + 1] << 8 | b[i + 2],
  ];

  /// Version 1 had at most one custom theme, without a name.
  void _readVersion1(Uint8List b) {
    if (b.length >= 5 + 3 * CustomTheme.roleCount) {
      _custom[builtIn] = CustomTheme(builtIn, 'Custom', _roles(b, 5));
    }
    if (_theme == 255) _theme = builtIn;
  }

  void _readThemes(Uint8List b) {
    if (b.length < 6 || b.length < 6 + b[5]) return;
    var at = 6 + b[5];
    _order = b.sublist(6, at);
    const fixed = 2 + 3 * CustomTheme.roleCount;
    while (at + fixed <= b.length) {
      final id = b[at], end = at + fixed + b[at + fixed - 1];
      if (id < builtIn || end > b.length) return;
      final name = utf8.decode(
        b.sublist(at + fixed, end),
        allowMalformed: true,
      );
      _custom[id] = CustomTheme(id, name, _roles(b, at + 1));
      at = end;
    }
  }

  static const minDigit = 45, maxDigit = 85, minNote = 60, maxNote = 100;
  static const builtIn = 4;
  final File _file;

  // ---- themes ----
  int _theme = 0;
  List<int> _order = [for (var i = 0; i < builtIn; i++) i];
  final _custom = <int, CustomTheme>{};

  int get theme => _theme;
  set theme(int id) {
    _theme = id;
    save();
  }

  /// All theme ids, in the order the player arranged them.
  List<int> get order => _order;
  CustomTheme? custom(int id) => _custom[id];
  bool get canAddTheme => _custom.length < 100;

  /// Adds a theme at the front of the list and starts using it.
  void addTheme(String name, List<int> roles) {
    var id = builtIn;
    while (_custom.containsKey(id)) {
      id++;
    }
    _custom[id] = CustomTheme(id, name, roles);
    _order = [id, ..._order];
    theme = id;
  }

  void changeTheme(int id, String name, List<int> roles) {
    _custom[id] = CustomTheme(id, name, roles);
    save();
  }

  void deleteTheme(int id) {
    if (_custom.remove(id) == null) return;
    _order = [..._order]..remove(id);
    if (_theme == id) _theme = _order.first;
    save();
  }

  /// [to] is the index after the theme has been taken out of the list.
  void moveTheme(int from, int to) {
    final list = [..._order];
    list.insert(to, list.removeAt(from));
    _order = list;
    save();
  }

  // ---- the rest ----
  /// Percent of a cell, and percent of a ninth of a cell.
  int digitSize = 66, noteSize = 84;
  int _flags = _timer | _sound | _vibration | _awake;

  static const _digitFirst = 1, _timer = 2, _sound = 4, _vibration = 8;
  static const _awake = 16;

  bool get digitFirst => _flags & _digitFirst != 0;
  bool get timer => _flags & _timer != 0;
  bool get sound => _flags & _sound != 0;
  bool get vibration => _flags & _vibration != 0;
  bool get awake => _flags & _awake != 0;
  set digitFirst(bool v) => _flag(_digitFirst, v);
  set timer(bool v) => _flag(_timer, v);
  set sound(bool v) => _flag(_sound, v);
  set vibration(bool v) => _flag(_vibration, v);
  set awake(bool v) => _flag(_awake, v);

  void _flag(int f, bool v) {
    _flags = v ? _flags | f : _flags & ~f;
    save();
  }

  /// Redraws without writing, for while a slider moves.
  void preview() => notifyListeners();

  void save() {
    final out = BytesBuilder(copy: false)
      ..add([2, _theme, _flags, digitSize, noteSize, _order.length, ..._order]);
    for (final t in _custom.values) {
      final name = utf8.encode(t.name);
      out
        ..addByte(t.id)
        ..add([
          for (final c in t.roles) ...[c >> 16 & 255, c >> 8 & 255, c & 255],
        ])
        ..addByte(name.length)
        ..add(name);
    }
    // Replaced in one step, so a crash cannot leave half a file.
    File('${_file.path}.new')
      ..writeAsBytesSync(out.takeBytes(), flush: true)
      ..renameSync(_file.path);
    notifyListeners();
  }
}
