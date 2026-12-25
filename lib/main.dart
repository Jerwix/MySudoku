import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'bank.dart';
import 'native.dart';
import 'store.dart';
import 'ui/menu_page.dart';
import 'ui/palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (data, dir) = await (
    rootBundle.load('assets/puzzles.bin'),
    filesDir(),
  ).wait;
  store = Store(Bank(Uint8List.sublistView(data)), dir);
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store.settings,
    builder: (context, _) {
      final p = Palette.byId(store.settings, store.settings.theme);
      return PaletteScope(
        palette: p,
        child: AnnotatedRegion(
          value: p.systemBars,
          child: MaterialApp(
            title: 'MySudoku',
            debugShowCheckedModeBanner: false,
            theme: p.theme,
            home: const MenuPage(),
          ),
        ),
      );
    },
  );
}
