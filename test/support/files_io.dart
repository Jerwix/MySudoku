import 'dart:io';

import 'package:sudoku/files.dart';
import 'package:sudoku/platform/platform_io.dart';

final _dir = Directory('${Directory.systemTemp.path}/sudoku_test_$pid');

/// Fresh each time, as after a restart, but over the same saved data.
Files openFiles() => IoFiles((_dir..createSync()).path);

void clearFiles() {
  if (_dir.existsSync()) _dir.deleteSync(recursive: true);
}
