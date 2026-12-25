import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import '../files.dart';

Future<Files> openFiles() async {
  try {
    final files = WebFiles();
    files.write('test', Uint8List(1));
    files.delete('test');
    // Asks the browser not to clear the saved games when space runs low.
    if (_has('storage')) web.window.navigator.storage.persist().toDart.ignore();
    return files;
  } catch (_) {
    return MemoryFiles(); // storage is blocked: playable, but not saved
  }
}

/// Without these, bold text would be drawn from the regular font. They come
/// with the app because it must work offline.
Future<void> prepare() async {
  final fonts = FontLoader('Roboto')
    ..addFont(rootBundle.load('assets/web/Roboto-Medium.ttf'))
    ..addFont(rootBundle.load('assets/web/Roboto-Bold.ttf'));
  await fonts.load();
}

bool _has(String name) => (web.window.navigator as JSObject).has(name);

const canQuit = false;
void quit() {}

/// On iPhone, games played in Safari are not seen by the installed app, and
/// Safari may clear them after a while.
final String? installHint = () {
  final browser = web.window.navigator;
  final apple =
      RegExp('iPhone|iPad|iPod').hasMatch(browser.userAgent) ||
      browser.userAgent.contains('Macintosh') && browser.maxTouchPoints > 1;
  final installed =
      web.window.matchMedia('(display-mode: standalone)').matches ||
      ((browser as JSObject)['standalone'] as JSBoolean?)?.toDart == true;
  return apple && !installed
      ? 'To keep your games, tap Share, then Add to Home Screen, '
            'and play from there.'
      : null;
}();

/// Behind the app and while it loads; read by index.html.
void showBackground(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  final css = '#${rgb.toRadixString(16).padLeft(6, '0')}';
  web.document.body?.style.background = css;
  (web.document.documentElement as web.HTMLElement?)?.style.background = css;
  try {
    web.window.localStorage.setItem('${WebFiles._prefix}background', css);
  } catch (_) {}
}

final canVibrate = _has('vibrate') && web.window.navigator.maxTouchPoints > 0;

/// localStorage holds text, so each file is `changed in ms,base64`.
class WebFiles implements Files {
  static const _prefix = 'mysudoku/';
  final _storage = web.window.localStorage;
  int _last = 0;

  @override
  Uint8List? read(String name) {
    final text = _storage.getItem('$_prefix$name');
    if (text == null) return null;
    try {
      return base64.decode(text.substring(text.indexOf(',') + 1));
    } on FormatException {
      return null;
    }
  }

  @override
  void write(String name, Uint8List bytes) {
    // Always later than the write before, so the order is never a tie.
    _last = max(DateTime.now().millisecondsSinceEpoch, _last + 1);
    _storage.setItem('$_prefix$name', '$_last,${base64.encode(bytes)}');
  }

  @override
  void append(String name, Uint8List bytes, {bool flush = false}) =>
      write(name, joinBytes(read(name), bytes));

  @override
  void delete(String name) => _storage.removeItem('$_prefix$name');

  @override
  List<String> list(String folder) {
    final start = '$_prefix$folder/', found = <(String, int)>[];
    for (var i = 0; i < _storage.length; i++) {
      final key = _storage.key(i)!;
      if (!key.startsWith(start)) continue;
      final changed = _storage.getItem(key)!.split(',').first;
      found.add((key.substring(start.length), int.tryParse(changed) ?? 0));
    }
    found.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final f in found) f.$1];
  }

  @override
  void close() {}
}

// ---- keeping the screen on ----
bool _awake = false;
web.WakeLockSentinel? _lock;
final _watching = () {
  // The browser drops the lock whenever the page is hidden.
  void shown(web.Event _) {
    if (_awake && web.document.visibilityState == 'visible') _requestLock();
  }

  web.document.addEventListener('visibilitychange', shown.toJS);
  return true;
}();

Future<void> _requestLock() async {
  try {
    final lock = await web.window.navigator.wakeLock.request('screen').toDart;
    if (_awake) {
      _lock = lock;
    } else {
      lock.release().toDart.ignore();
    }
  } catch (_) {} // refused, for example in battery saver
}

void keepAwake(bool on) {
  if (!_has('wakeLock') || !_watching) return;
  _awake = on;
  if (on) {
    _requestLock();
  } else {
    _lock?.release().toDart.ignore();
    _lock = null;
  }
}

// ---- sound: the same notes as tools/make_sounds.py ----
const _sounds = [
  (0.18, [(1400, 0.0, 0.03)]),
  (0.4, [(620, 0.0, 0.07)]),
  (0.3, [(523, 0.0, 0.3), (659, 0.11, 0.3), (784, 0.22, 0.45)]),
];

final web.AudioContext _audio = () {
  // On iPhone: obey the silent switch and leave other music playing.
  final session = (web.window.navigator as JSObject)['audioSession'];
  if (session != null) (session as JSObject)['type'] = 'ambient'.toJS;
  final audio = web.AudioContext();
  // Browsers only allow sound after a finished tap.
  void allow(web.Event _) {
    if (audio.state != 'running') audio.resume().toDart.ignore();
  }

  for (final e in ['pointerup', 'touchend', 'click']) {
    web.window.addEventListener(e, allow.toJS, true.toJS);
  }
  return audio;
}();

void playSound(int sound) {
  try {
    if (_audio.state != 'running') _audio.resume().toDart.ignore();
    final (volume, notes) = _sounds[sound];
    for (final (pitch, start, length) in notes) {
      for (final (times, share) in [(1, 0.8), (2, 0.2)]) {
        final at = _audio.currentTime + start, end = at + length;
        final gain = _audio.createGain()..connect(_audio.destination);
        gain.gain
          ..setValueAtTime(0, at)
          ..linearRampToValueAtTime(volume * share, at + 0.002)
          ..exponentialRampToValueAtTime(volume * share * exp(-5), end);
        _audio.createOscillator()
          ..frequency.value = pitch * times
          ..connect(gain)
          ..start(at)
          ..stop(end);
      }
    }
  } catch (_) {} // no sound is not worth interrupting a game for
}
