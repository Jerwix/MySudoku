import 'package:material_ui/material_ui.dart';

import '../bank.dart';
import '../platform/platform.dart';
import '../store.dart';
import '../version.dart';
import 'common.dart';
import 'game_page.dart';
import 'history_page.dart';
import 'menu_art.dart';
import 'mini_board.dart';
import 'palette.dart';
import 'profile_page.dart';
import 'settings_page.dart';
import 'tutorial_page.dart';

class MenuPage extends StatefulWidget {
  const MenuPage({super.key});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  Future<void> _open(Widget page) async {
    await go<void>(context, page);
    if (mounted) setState(() {}); // Continue may have appeared or gone
  }

  Future<void> _play() async {
    final background = Palette.of(context).background;
    final d = isWide(context)
        ? await showDialog<int>(
            context: context,
            builder: (_) => Dialog(
              backgroundColor: background,
              child: const SizedBox(
                width: 340,
                child: Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: _Difficulties(),
                ),
              ),
            ),
          )
        : await showModalBottomSheet<int>(
            context: context,
            backgroundColor: background,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (_) => const _Difficulties(),
          );
    if (d == null || !mounted) return;
    final id = store.pick(d);
    if (id >= 0) await _open(GamePage(id: id));
  }

  @override
  Widget build(BuildContext context) {
    final muted = Palette.of(context).muted;
    final top = Row(
      children: [
        Text(
          'v$appVersion',
          style: TextStyle(color: muted.withValues(alpha: 0.7), fontSize: 12),
        ),
        const Spacer(),
        IconButton(
          onPressed: () => _open(const TutorialPage()),
          tooltip: 'How to play',
          iconSize: 32,
          icon: const Icon(Icons.help_outline),
        ),
        IconButton(
          onPressed: () => _open(const ProfilePage()),
          tooltip: 'Profile',
          iconSize: 32,
          icon: const Icon(Icons.account_circle_outlined),
        ),
      ],
    );
    final items = [
      if (store.hasUnfinished)
        _Item('Continue', () => _open(const ContinuePage()), main: true),
      _Item('Play', _play, main: !store.hasUnfinished),
      _Item('History', () => _open(const HistoryPage())),
      _Item('Settings', () => _open(const SettingsPage())),
      if (canQuit) _Item('Quit', quit),
      if (installHint case final hint?)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
        ),
    ];
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: DriftingDigits()),
          SafeArea(
            child: isWide(context)
                ? Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: const SelfSolvingBoard(),
                          ),
                        ),
                        const SizedBox(width: 48),
                        SizedBox(
                          width: 280,
                          child: SingleChildScrollView(
                            child: Column(children: [top, ...items]),
                          ),
                        ),
                      ],
                    ),
                  )
                : PhoneSized(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                      child: Column(
                        children: [
                          top,
                          const Expanded(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: SelfSolvingBoard(),
                            ),
                          ),
                          ...items,
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.label, this.onTap, {this.main = false});
  final String label;
  final VoidCallback onTap;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          backgroundColor: main ? p.accent : p.surface,
          foregroundColor: main ? p.onAccent : p.text,
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

class _Difficulties extends StatelessWidget {
  const _Difficulties();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var d = 0; d < 4; d++)
            _Item(difficultyNames[d], () => Navigator.pop(context, d)),
        ],
      ),
    ),
  );
}

class ContinuePage extends StatefulWidget {
  const ContinuePage({super.key});

  @override
  State<ContinuePage> createState() => _ContinuePageState();
}

class _ContinuePageState extends State<ContinuePage> {
  late List<int> _ids = store.unfinished();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return TitledPage(
      title: 'Continue',
      child: _ids.isEmpty
          ? const Empty('No unfinished puzzles.')
          : ListView.builder(
              itemCount: _ids.length,
              itemExtent: 76,
              itemBuilder: (context, i) {
                final g = store.peek(_ids[i]);
                final given = store.bank.givenCount(_ids[i]);
                final done = (g.filled - given) / (81 - given);
                return ListTile(
                  leading: MiniBoard(cells: g.cells, givens: g.puzzle.givens),
                  title: Text(difficultyNames[g.puzzle.difficulty]),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(
                      value: done,
                      color: p.accent,
                      backgroundColor: p.line,
                    ),
                  ),
                  trailing: Text(
                    '${(done * 100).floor()}%   ${clock(g.seconds)}',
                    style: const TextStyle(fontSize: 15, fontFeatures: tabular),
                  ),
                  onTap: () async {
                    await go<void>(context, GamePage(id: _ids[i]));
                    if (!context.mounted) return;
                    setState(() => _ids = store.unfinished());
                    if (_ids.isEmpty) Navigator.pop(context);
                  },
                );
              },
            ),
    );
  }
}
