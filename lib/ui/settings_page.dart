import 'package:material_ui/material_ui.dart';

import '../platform/platform.dart';
import '../store.dart';
import 'common.dart';
import 'palette.dart';
import 'preview.dart';
import 'spot.dart';
import 'themes_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  /// How many themes fit next to the button that opens all of them.
  static const shown = 4;

  @override
  Widget build(BuildContext context) => TitledPage(
    title: 'Settings',
    child: ListenableBuilder(
      listenable: store.settings,
      builder: (context, _) {
        final s = store.settings, p = Palette.of(context);
        Widget title(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text(
            t,
            style: TextStyle(color: p.accent, fontWeight: FontWeight.w600),
          ),
        );
        Widget toggle(
          String t,
          bool on,
          ValueChanged<bool> set, [
          String? sub,
        ]) => Spot(
          t,
          child: SwitchListTile(
            title: Text(t),
            subtitle: sub == null ? null : Text(sub),
            value: on,
            onChanged: set,
          ),
        );
        Widget choice<T>(
          String spot,
          Map<T, String> names,
          T on,
          ValueChanged<T> set,
          String about,
        ) => Spot(
          spot,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<T>(
                  showSelectedIcon: false,
                  segments: [
                    for (final e in names.entries)
                      ButtonSegment(value: e.key, label: Text(e.value)),
                  ],
                  selected: {on},
                  onSelectionChanged: (v) => set(v.first),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(about, style: TextStyle(color: p.muted)),
              ),
            ],
          ),
        );
        Widget size(String t, int v, int lo, int hi, ValueChanged<int> set) =>
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  SizedBox(width: 56, child: Text(t)),
                  Expanded(
                    child: Slider(
                      value: v.toDouble(),
                      min: lo.toDouble(),
                      max: hi.toDouble(),
                      onChanged: (x) {
                        set(x.round());
                        s.preview();
                      },
                      onChangeEnd: (_) => s.save(),
                    ),
                  ),
                ],
              ),
            );
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title('Colours'),
              Spot(
                'colours',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      for (final id in s.order.take(shown))
                        Expanded(
                          child: ThemeTile(
                            Palette.byId(s, id),
                            on: s.theme == id,
                            onTap: () => s.theme = id,
                          ),
                        ),
                      Expanded(
                        child: ThemeTile.more(
                          on: !s.order.take(shown).contains(s.theme),
                          onTap: () => go<void>(context, const ThemesPage()),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              title('Font size'),
              Spot(
                'fonts',
                child: Column(
                  children: [
                    const BoardPreview(),
                    const SizedBox(height: 8),
                    size(
                      'Digits',
                      s.digitSize,
                      Settings.minDigit,
                      Settings.maxDigit,
                      (v) => s.digitSize = v,
                    ),
                    size(
                      'Notes',
                      s.noteSize,
                      Settings.minNote,
                      Settings.maxNote,
                      (v) => s.noteSize = v,
                    ),
                  ],
                ),
              ),
              title('Game'),
              choice(
                'order',
                const {false: 'Cell first', true: 'Number first'},
                s.digitFirst,
                (v) => s.digitFirst = v,
                s.digitFirst
                    ? 'Choose a number or Erase, then tap the cells to use it on.'
                    : 'Choose a cell, then tap the number to put in it.',
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
                child: Text('Highlight', style: TextStyle(fontSize: 16)),
              ),
              choice(
                'highlight',
                const {
                  Highlight.none: 'None',
                  Highlight.limited: 'Limited',
                  Highlight.full: 'Full',
                },
                s.highlight,
                (v) => s.highlight = v,
                switch (s.highlight) {
                  Highlight.none => 'The chosen number does not light up.',
                  Highlight.limited =>
                    'Lights up the cells that have the chosen number.',
                  Highlight.full =>
                    'Also lights up the rows, columns and boxes it covers.',
                },
              ),
              const SizedBox(height: 8),
              toggle('Show timer', s.timer, (v) => s.timer = v),
              toggle(
                'Keep screen on',
                s.awake,
                (v) => s.awake = v,
                'While playing',
              ),
              title('Feedback'),
              toggle('Sound', s.sound, (v) => s.sound = v),
              if (canVibrate)
                toggle('Vibration', s.vibration, (v) => s.vibration = v),
              title('Menu'),
              toggle('Menu animation', s.menuMoves, (v) => s.menuMoves = v),
            ],
          ),
        );
      },
    ),
  );
}
