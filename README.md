# MySudoku

Offline Android sudoku for personal use: no ads, no internet permission.

## Download

[Latest version](https://github.com/Jerwix/MySudoku/releases/latest): download `MySudoku.apk` on the phone and open it.
Needs Android 9 or newer on a 64-bit phone. To update, install the new file over the old one; do not uninstall first, or saved games are lost.

## Build and install

```
flutter build apk --release --target-platform android-arm64
flutter install --release
```

`flutter install` may uninstall the old version first, which deletes saved games.
To update and keep them, use `adb install -r build/app/outputs/flutter-apk/app-release.apk`.

The app is signed with this PC's debug key (`%USERPROFILE%\.android\debug.keystore`).
Android only accepts updates signed with the same key, so keep a copy of that file.

## Layout

| Path | What |
|---|---|
| `sudoku-20-bytes.md`, `sudoku_solver.hpp` | the puzzle format and the solver |
| `tools/sudoku_codec.hpp` | the C++ code from the guide, unchanged |
| `tools/pack_bank.cpp` | builds `assets/puzzles.bin`; describes its layout |
| `tools/bench_decode.dart` | decoder speed |
| `tools/make_sounds.py` | the three sounds |
| `lib/codec.dart`, `lib/bank.dart` | decoder and puzzle access |
| `lib/game.dart` | rules, undo, and the 4-byte move format |
| `lib/store.dart` | saved games, history, settings |
| `lib/ui/palette.dart` | colour palettes |

Puzzle IDs are positions in `puzzles.bin` and are used by saved games and history:
only ever add puzzles at the end.

Puzzles: [Sudoku Exchange Puzzle Bank](https://github.com/grantm/sudoku-exchange-puzzle-bank), public domain.
