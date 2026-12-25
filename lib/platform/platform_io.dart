import 'dart:io';

import 'package:flutter/services.dart';

import '../files.dart';

// See MainActivity.kt.
const _channel = MethodChannel('sudoku');

Future<Files> openFiles() async =>
    IoFiles((await _channel.invokeMethod<String>('filesDir'))!);

Future<void> prepare() async {}

const canQuit = true, canVibrate = true;
const String? installHint = null;
void showBackground(Color color) {}
void quit() => SystemNavigator.pop();
void keepAwake(bool on) => _channel.invokeMethod<void>('awake', on).ignore();
void playSound(int sound) =>
    _channel.invokeMethod<void>('sound', sound).ignore();

class IoFiles implements Files {
  IoFiles(this.dir);
  final String dir;

  // Moves are appended to one file many times over, so it stays open.
  RandomAccessFile? _open;
  String? _openName;

  File _file(String name) => File('$dir/$name');

  @override
  Uint8List? read(String name) {
    final f = _file(name);
    return f.existsSync() ? f.readAsBytesSync() : null;
  }

  @override
  void write(String name, Uint8List bytes) {
    if (_openName == name) close();
    final f = _file(name);
    f.parent.createSync(recursive: true);
    File('${f.path}.new')
      ..writeAsBytesSync(bytes, flush: true)
      ..renameSync(f.path);
  }

  @override
  void append(String name, Uint8List bytes, {bool flush = false}) {
    if (_openName != name) {
      close();
      final f = _file(name);
      f.parent.createSync(recursive: true);
      _open = f.openSync(mode: FileMode.append);
      _openName = name;
    }
    _open!.writeFromSync(bytes);
    if (flush) {
      _open!.flushSync();
      close();
    }
  }

  @override
  void delete(String name) {
    if (_openName == name) close();
    final f = _file(name);
    if (f.existsSync()) f.deleteSync();
  }

  @override
  List<String> list(String folder) {
    final d = Directory('$dir/$folder');
    if (!d.existsSync()) return [];
    final found = [
      for (final f in d.listSync())
        (f.uri.pathSegments.last, f.statSync().modified),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final f in found) f.$1];
  }

  @override
  void close() {
    _open?.closeSync();
    _open = null;
    _openName = null;
  }
}
