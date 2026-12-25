import 'package:material_ui/material_ui.dart';

import '../store.dart';
import 'common.dart';
import 'palette.dart';
import 'settings_page.dart';
import 'theme_edit_page.dart';

/// Every theme, in the order the player wants them.
class ThemesPage extends StatelessWidget {
  const ThemesPage({super.key});

  Future<void> _delete(BuildContext context, CustomTheme t) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${t.name}?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Delete',
              style: TextStyle(color: Palette.of(context).error),
            ),
          ),
        ],
      ),
    );
    if (yes == true) store.settings.deleteTheme(t.id);
  }

  @override
  Widget build(BuildContext context) => TitledPage(
    title: 'Themes',
    child: ListenableBuilder(
      listenable: store.settings,
      builder: (context, _) {
        final s = store.settings, p = Palette.of(context);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'The first four are shown in Settings. '
                'Drag the handle to change the order.',
                style: TextStyle(color: p.muted),
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                itemCount: s.order.length,
                onReorderItem: s.moveTheme,
                itemBuilder: (context, i) {
                  final id = s.order[i], custom = s.custom(id);
                  final q = Palette.byId(s, id), on = s.theme == id;
                  return Material(
                    key: ValueKey(id),
                    color: p.background,
                    shape: i == SettingsPage.shown - 1
                        ? Border(bottom: BorderSide(color: p.muted))
                        : null,
                    child: ListTile(
                      minTileHeight: 72,
                      contentPadding: const EdgeInsets.only(left: 16),
                      onTap: () => s.theme = id,
                      selected: on,
                      leading: SizedBox.square(
                        dimension: 52,
                        child: ThemeSquare(q, on: on),
                      ),
                      title: Text(
                        q.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (custom != null) ...[
                            IconButton(
                              tooltip: 'Edit ${custom.name}',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  go<void>(context, ThemeEditPage(custom)),
                            ),
                            IconButton(
                              tooltip: 'Delete ${custom.name}',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(context, custom),
                            ),
                          ],
                          ReorderableDragStartListener(
                            index: i,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Icon(Icons.drag_handle, color: p.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: s.canAddTheme
                    ? () => go<void>(context, const ThemeEditPage(null))
                    : null,
                icon: const Icon(Icons.add),
                label: const Text('New theme'),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Four sample cells in a theme's colours.
class ThemeSquare extends StatelessWidget {
  const ThemeSquare(this.colors, {super.key, required this.on});
  final Palette colors;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final q = colors;
    Widget cell(Color fill, Color ink, String d) => Expanded(
      child: ColoredBox(
        color: fill,
        child: Center(
          child: Text(d, style: TextStyle(color: ink, fontSize: 16)),
        ),
      ),
    );
    Widget row(List<Widget> cells) => Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: cells,
      ),
    );
    return _Frame(
      on: on,
      child: ExcludeSemantics(
        child: Column(
          children: [
            row([cell(q.surface, q.given, '1'), cell(q.seen, q.entered, '2')]),
            row([cell(q.same, q.onSame, '3'), cell(q.background, q.text, '4')]),
          ],
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), radius = BorderRadius.circular(12);
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: p.surface, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: on ? p.accent : p.line, width: on ? 3 : 1),
        ),
        child: child,
      ),
    );
  }
}

/// A theme in the row in Settings, or the button that opens the whole list.
class ThemeTile extends StatelessWidget {
  const ThemeTile(
    Palette this.colors, {
    super.key,
    required this.on,
    required this.onTap,
  });
  const ThemeTile.more({super.key, required this.on, required this.onTap})
    : colors = null;
  final Palette? colors;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context), q = colors;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              if (q == null)
                _Frame(
                  on: on,
                  child: Icon(Icons.more_horiz, color: p.text),
                )
              else
                ThemeSquare(q, on: on),
              const SizedBox(height: 6),
              Text(
                q?.name ?? 'More',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: on ? p.accent : p.text,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
