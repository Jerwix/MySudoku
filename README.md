# MySudoku

Offline sudoku for Android, iPhone and the browser: 40,000 puzzles, no ads.

## Play

**iPhone or computer:** open https://jerwix.github.io/MySudoku/. On an iPhone, tap Share, then Add to Home Screen, and play from there: that keeps the games and works offline.

**Android:** download `MySudoku.apk` from the [latest version](https://github.com/Jerwix/MySudoku/releases/latest) on the phone and open it.
Needs Android 9 or newer on a 64-bit phone. To update, install the new file over the old one; do not uninstall first, or saved games are lost.

## Build and install

```
flutter build apk --release --target-platform android-arm64
flutter install --release
```

`flutter install` may uninstall the old version first, which deletes saved games.
To update and keep them, use `adb install -r build/app/outputs/flutter-apk/app-release.apk`.

## Web version

Every push to `main` is tested, built and published by `.github/workflows/web.yml`. To build it by hand:

```
flutter build web --release --no-web-resources-cdn --base-href /MySudoku/
python tools/finish_web.py
```

An open app downloads the new version in the background and uses it the next time it starts.

## Layout

| Path | What |
|---|---|
| `sudoku-20-bytes.md`, `sudoku_solver.hpp` | the puzzle format and the solver |
| `tools/sudoku_codec.hpp` | the C++ code from the guide, unchanged |
| `tools/pack_bank.cpp` | builds `assets/puzzles.bin`; describes its layout |
| `tools/bench_decode.dart` | decoder speed |
| `tools/make_sounds.py` | the three sounds |
| `tools/make_web_assets.py` | icons and fonts of the web version |
| `tools/finish_web.py`, `tools/sw.js` | offline use of the web version |
| `lib/platform/` | what differs between Android and the browser: files, sound, screen |
| `lib/codec.dart`, `lib/bank.dart` | decoder and puzzle access |
| `lib/game.dart` | rules, undo, and the 4-byte move format |
| `lib/store.dart` | saved games, history, settings |
| `lib/ui/palette.dart` | colour palettes |
| `lib/ui/game_view.dart` | the game screen, shared by games and the tutorial |
| `lib/ui/tutorial_page.dart` | How to play: the steps and their texts |
| `lib/version.dart` | version shown in the menu; keep equal to `pubspec.yaml` |

Puzzle IDs are positions in `puzzles.bin` and are used by saved games and history:
only ever add puzzles at the end.

Puzzles: [Sudoku Exchange Puzzle Bank](https://github.com/grantm/sudoku-exchange-puzzle-bank), public domain.
