import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../store.dart';

/// Every colour in the app, by role. A new palette is one more entry in [all].
class Palette {
  const Palette({
    required this.name,
    required this.dark,
    required this.background,
    required this.surface,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.line,
    required this.boldLine,
    required this.given,
    required this.entered,
    required this.note,
    required this.seen,
    required this.same,
    required this.onSame,
    required this.selected,
    required this.error,
    required this.errorFill,
  });
  final String name;
  final bool dark;

  /// Page, and cards, buttons and the grid on top of it.
  final Color background, surface;
  final Color text, muted, accent, onAccent;
  final Color line, boldLine;

  /// Digits that came with the puzzle, the player's digits, and notes.
  final Color given, entered, note;

  /// Cells the chosen digit sees, cells and notes holding it, and their text.
  final Color seen, same, onSame;

  /// Outline of the chosen cell.
  final Color selected;
  final Color error, errorFill;

  static const all = [
    Palette(
      name: 'Light',
      dark: false,
      background: Color(0xFFF3F5F9),
      surface: Color(0xFFFFFFFF),
      text: Color(0xFF1B2333),
      muted: Color(0xFF5D677A),
      accent: Color(0xFF2F5FD0),
      onAccent: Color(0xFFFFFFFF),
      line: Color(0xFFC9D0DC),
      boldLine: Color(0xFF465067),
      given: Color(0xFF1B2333),
      entered: Color(0xFF2F5FD0),
      note: Color(0xFF5D677A),
      seen: Color(0xFFE1E9FA),
      same: Color(0xFF2F5FD0),
      onSame: Color(0xFFFFFFFF),
      selected: Color(0xFFE08A00),
      error: Color(0xFFC3202F),
      errorFill: Color(0xFFFBDADD),
    ),
    Palette(
      name: 'Dark',
      dark: true,
      background: Color(0xFF161B26),
      surface: Color(0xFF202736),
      text: Color(0xFFE7EBF3),
      muted: Color(0xFF9BA6BA),
      accent: Color(0xFF7FA6FF),
      onAccent: Color(0xFF0F1830),
      line: Color(0xFF3A4458),
      boldLine: Color(0xFF8A96AD),
      given: Color(0xFFE7EBF3),
      entered: Color(0xFF8FB2FF),
      note: Color(0xFF9BA6BA),
      seen: Color(0xFF2C3852),
      same: Color(0xFF7FA6FF),
      onSame: Color(0xFF0F1830),
      selected: Color(0xFFFFC04D),
      error: Color(0xFFFF8A8F),
      errorFill: Color(0xFF55232B),
    ),
    Palette(
      name: 'Black',
      dark: true,
      background: Color(0xFF000000),
      surface: Color(0xFF0B0B0B),
      text: Color(0xFFE6E6E6),
      muted: Color(0xFF999999),
      accent: Color(0xFF3FCF9B),
      onAccent: Color(0xFF00170F),
      line: Color(0xFF2B2B2B),
      boldLine: Color(0xFF7C7C7C),
      given: Color(0xFFE6E6E6),
      entered: Color(0xFF55DBAA),
      note: Color(0xFF999999),
      seen: Color(0xFF12291F),
      same: Color(0xFF3FCF9B),
      onSame: Color(0xFF00170F),
      selected: Color(0xFFFFC04D),
      error: Color(0xFFFF8080),
      errorFill: Color(0xFF451518),
    ),
    Palette(
      name: 'Paper',
      dark: false,
      background: Color(0xFFEFE6D4),
      surface: Color(0xFFFAF4E6),
      text: Color(0xFF3A2E22),
      muted: Color(0xFF705F4C),
      accent: Color(0xFF9A4A22),
      onAccent: Color(0xFFFFF8EC),
      line: Color(0xFFD3C4A8),
      boldLine: Color(0xFF6B5842),
      given: Color(0xFF3A2E22),
      entered: Color(0xFF9A4A22),
      note: Color(0xFF705F4C),
      seen: Color(0xFFEEDFC0),
      same: Color(0xFF9A4A22),
      onSame: Color(0xFFFFF8EC),
      selected: Color(0xFF2E7A6B),
      error: Color(0xFFB3141F),
      errorFill: Color(0xFFF6CFC6),
    ),
  ];

  /// The colours a custom theme chooses; the rest follow from them. Their
  /// order is part of settings.bin.
  static const roleNames = [
    'Background',
    'Grid and buttons',
    'Text and start digits',
    'Your digits',
    'Notes and small text',
    'Accent and selected number',
    'Highlighted cells',
    'Lines',
    'Selected cell',
    'Mistakes',
  ];

  List<int> get roles => [
    for (final c in [
      background,
      surface,
      given,
      entered,
      note,
      accent,
      seen,
      line,
      selected,
      error,
    ])
      c.toARGB32() & 0xFFFFFF,
  ];

  factory Palette.custom(String name, List<int> roles) {
    final c = [for (final r in roles) Color(0xFF000000 | r)];
    final onAccent = c[5].computeLuminance() > 0.18
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    return Palette(
      name: name,
      dark: c[0].computeLuminance() < 0.18,
      background: c[0],
      surface: c[1],
      text: c[2],
      given: c[2],
      entered: c[3],
      note: c[4],
      muted: c[4],
      accent: c[5],
      same: c[5],
      onAccent: onAccent,
      onSame: onAccent,
      seen: c[6],
      line: c[7],
      boldLine: Color.lerp(c[7], c[2], 0.5)!,
      selected: c[8],
      error: c[9],
      errorFill: Color.lerp(c[1], c[9], 0.2)!,
    );
  }

  static final _built = Expando<Palette>();

  /// The palette of a theme id; a custom one is built once per change.
  static Palette byId(Settings s, int id) {
    final t = s.custom(id);
    return t == null ? all[id] : _built[t] ??= Palette.custom(t.name, t.roles);
  }

  static Palette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaletteScope>()!.palette;

  SystemUiOverlayStyle get systemBars =>
      (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        // A browser colours the bar around the page with this.
        statusBarColor: kIsWeb ? background : Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      );

  ThemeData get theme {
    final scheme = ColorScheme(
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      secondaryContainer: seen,
      onSecondaryContainer: text,
      error: error,
      onError: surface,
      surface: background,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: surface,
      surfaceContainerHighest: line,
      surfaceTint: Colors.transparent,
      outline: muted,
      outlineVariant: line,
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      sliderTheme: SliderThemeData(inactiveTrackColor: line),
      splashFactory: InkRipple.splashFactory,
    );
  }
}

class PaletteScope extends InheritedWidget {
  const PaletteScope({super.key, required this.palette, required super.child});
  final Palette palette;
  @override
  bool updateShouldNotify(PaletteScope old) => palette != old.palette;
}
