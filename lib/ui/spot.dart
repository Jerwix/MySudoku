import 'package:material_ui/material_ui.dart';

/// Names a part of the screen that the tutorial points at. Does nothing else.
class Spot extends StatelessWidget {
  const Spot(this.name, {super.key, required this.child});
  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keys = context.dependOnInheritedWidgetOfExactType<Spots>()?.keys;
    return keys == null
        ? child
        : KeyedSubtree(
            key: keys.putIfAbsent(name, () => GlobalKey(debugLabel: name)),
            child: child,
          );
  }
}

/// Lets the tutorial find every [Spot] below it.
class Spots extends InheritedWidget {
  const Spots({super.key, required this.keys, required super.child});
  final Map<String, GlobalKey> keys;

  @override
  bool updateShouldNotify(Spots old) => keys != old.keys;
}
