import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'bank.dart';
import 'platform/platform.dart';
import 'store.dart';
import 'ui/common.dart';
import 'ui/menu_page.dart';
import 'ui/palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (data, files, _) = await (
    rootBundle.load('assets/puzzles.bin'),
    openFiles(),
    prepare(),
  ).wait;
  store = Store(Bank(Uint8List.sublistView(data)), files);
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store.settings,
    builder: (context, _) {
      final p = Palette.byId(store.settings, store.settings.theme);
      showBackground(p.background);
      return PaletteScope(
        palette: p,
        child: AnnotatedRegion(
          value: p.systemBars,
          child: MaterialApp(
            title: 'MySudoku',
            debugShowCheckedModeBanner: false,
            color: p.background,
            theme: p.theme,
            builder: (_, child) => Zoom(child: child!),
            home: const MenuPage(),
          ),
        ),
      );
    },
  );
}
