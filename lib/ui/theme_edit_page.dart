import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../store.dart';
import 'common.dart';
import 'palette.dart';
import 'preview.dart';

/// Makes a new theme, starting from the one in use, or changes [theme].
/// The page wears the theme being edited; nothing is kept until Save.
class ThemeEditPage extends StatefulWidget {
  const ThemeEditPage(this.theme, {super.key});
  final CustomTheme? theme;

  @override
  State<ThemeEditPage> createState() => _ThemeEditPageState();
}

class _ThemeEditPageState extends State<ThemeEditPage> {
  final Settings _settings = store.settings;
  late final List<int> _startRoles =
      widget.theme?.roles ?? Palette.byId(_settings, _settings.theme).roles;
  late final String _startName = widget.theme?.name ?? _freeName();
  late final _name = TextEditingController(text: _startName);
  late final _draft = ValueNotifier(Palette.custom('', _startRoles));

  String _freeName() {
    final used = {for (final id in _settings.order) _settings.custom(id)?.name};
    var n = 1;
    while (used.contains(n == 1 ? 'Custom' : 'Custom $n')) {
      n++;
    }
    return n == 1 ? 'Custom' : 'Custom $n';
  }

  bool get _changed =>
      _name.text.trim() != _startName ||
      !listEquals(_draft.value.roles, _startRoles);

  @override
  void dispose() {
    _name.dispose();
    _draft.dispose();
    super.dispose();
  }

  void _save() {
    final typed = _name.text.trim();
    final name = typed.isEmpty ? _startName : typed, t = widget.theme;
    if (t == null) {
      _settings.addTheme(name, _draft.value.roles);
    } else {
      _settings.changeTheme(t.id, name, _draft.value.roles);
    }
    Navigator.pop(context);
  }

  Future<void> _leave() async {
    if (!_changed) return Navigator.pop(context);
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save this theme?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || save == null) return;
    save ? _save() : Navigator.pop(context);
  }

  void _edit(int role) {
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.transparent, // the preview stays visible
      elevation: 0,
      isScrollControlled: true,
      builder: (_) => _Wearing(_draft, (_) => _Picker(_draft, role)),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _leave();
    },
    child: _Wearing(_draft, (context) {
      final p = Palette.of(context), colours = p.roles;
      return TitledPage(
        title: widget.theme == null ? 'New theme' : 'Edit theme',
        action: FilledButton(onPressed: _save, child: const Text('Save')),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _name,
                maxLength: CustomTheme.maxName,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  counterText: '',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const BoardPreview(everyColour: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 24),
                children: [
                  for (final (i, name) in Palette.roleNames.indexed)
                    ListTile(
                      title: Text(name),
                      trailing: Container(
                        width: 44,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Color(0xFF000000 | colours[i]),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.muted),
                        ),
                      ),
                      onTap: () => _edit(i),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }),
  );
}

/// Shows what is inside in the colours being edited.
class _Wearing extends StatelessWidget {
  const _Wearing(this.draft, this.builder);
  final ValueListenable<Palette> draft;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: draft,
    builder: (context, p, _) => PaletteScope(
      palette: p,
      child: Theme(
        data: p.theme,
        child: AnnotatedRegion(
          value: p.systemBars,
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

class _Picker extends StatefulWidget {
  const _Picker(this.draft, this.role);
  final ValueNotifier<Palette> draft;
  final int role;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  // Kept as HSV: going through grey or black must not lose the hue.
  late HSVColor _hsv = HSVColor.fromColor(
    Color(0xFF000000 | widget.draft.value.roles[widget.role]),
  );

  void _set(HSVColor c) {
    setState(() => _hsv = c);
    final roles = widget.draft.value.roles;
    roles[widget.role] = c.toColor().toARGB32() & 0xFFFFFF;
    widget.draft.value = Palette.custom('', roles);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), c = _hsv;
    Widget slider(
      String name,
      double value,
      double max,
      List<Color> track,
      ValueChanged<double> set,
    ) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          SizedBox(width: 84, child: Text(name)),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 18,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: track),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: p.muted),
                  ),
                ),
                SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 18,
                    activeTrackColor: Colors.transparent,
                    inactiveTrackColor: Colors.transparent,
                    thumbColor: p.text,
                    overlayColor: Colors.transparent,
                  ),
                  child: Slider(value: value, max: max, onChanged: set),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: p.line),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      Palette.roleNames[widget.role],
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ],
              ),
              slider('Colour', c.hue, 360, [
                for (var h = 0; h <= 360; h += 60)
                  HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor(),
              ], (v) => _set(c.withHue(v))),
              slider('Intensity', c.saturation, 1, [
                c.withSaturation(0).toColor(),
                c.withSaturation(1).toColor(),
              ], (v) => _set(c.withSaturation(v))),
              slider('Brightness', c.value, 1, [
                Colors.black,
                c.withValue(1).toColor(),
              ], (v) => _set(c.withValue(v))),
            ],
          ),
        ),
      ),
    );
  }
}
