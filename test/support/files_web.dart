import 'package:sudoku/files.dart';
import 'package:sudoku/platform/platform_web.dart';
import 'package:web/web.dart';

/// Fresh each time, as after a restart, but over the same saved data.
Files openFiles() => WebFiles();

void clearFiles() => window.localStorage.clear();
