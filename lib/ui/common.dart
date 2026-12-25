import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'palette.dart';

String clock(int s) {
  String two(int n) => n.toString().padLeft(2, '0');
  final m = s ~/ 60 % 60, h = s ~/ 3600;
  return h > 0 ? '$h:${two(m)}:${two(s % 60)}' : '$m:${two(s % 60)}';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String date(int unixSeconds) {
  final t = DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);
  final minute = t.minute.toString().padLeft(2, '0');
  return '${t.day} ${_months[t.month - 1]} ${t.year}, ${t.hour}:$minute';
}

const tabular = [FontFeature.tabularFigures()];

Future<T?> go<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

/// Whether the grid and the controls go side by side, as on a computer.
bool isWide(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.width >= 640 && s.width > s.height * 0.85;
}

/// Enlarges the whole app on screens with more room than it needs.
class Zoom extends StatelessWidget {
  const Zoom({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context), size = media.size;
    final needs = isWide(context) ? const Size(968, 620) : const Size(480, 960);
    final k = min(
      size.width / needs.width,
      size.height / needs.height,
    ).clamp(1.0, 2.0);
    return FittedBox(
      child: SizedBox.fromSize(
        size: size / k,
        child: MediaQuery(
          data: media.copyWith(
            size: size / k,
            devicePixelRatio: media.devicePixelRatio * k,
            padding: media.padding / k,
            viewPadding: media.viewPadding / k,
            viewInsets: media.viewInsets / k,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Keeps [child] the size of a phone in the middle of a larger screen.
class PhoneSized extends StatelessWidget {
  const PhoneSized({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480, maxHeight: 960),
      child: child,
    ),
  );
}

/// A page with a title and a back button.
class TitledPage extends StatelessWidget {
  const TitledPage({
    super.key,
    required this.title,
    required this.child,
    this.action,
  });
  final String title;
  final Widget child;

  /// Shown at the right end of the title bar.
  final Widget? action;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Palette.of(context).background,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Scaffold(
          appBar: AppBar(
            title: Text(title),
            actions: action == null
                ? null
                : [action!, const SizedBox(width: 16)],
            backgroundColor: Palette.of(context).background,
            scrolledUnderElevation: 0,
          ),
          body: SafeArea(top: false, child: child),
        ),
      ),
    ),
  );
}

class Empty extends StatelessWidget {
  const Empty(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: Palette.of(context).muted, fontSize: 16),
      ),
    ),
  );
}
