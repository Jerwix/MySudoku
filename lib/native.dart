// The few things Flutter needs Android for; see MainActivity.kt.
import 'package:flutter/services.dart';

import 'game.dart';
import 'store.dart';

const _channel = MethodChannel('sudoku');

Future<String> filesDir() async =>
    (await _channel.invokeMethod<String>('filesDir'))!;

void keepAwake(bool on) => _channel.invokeMethod<void>('awake', on).ignore();

/// Sound and vibration for the result of a tap, as set by the player.
void feedback(Fx fx) {
  if (fx == Fx.none) return;
  if (store.settings.sound) {
    final sound = switch (fx) {
      Fx.place || Fx.wrong => 1,
      Fx.solved => 2,
      _ => 0,
    };
    _channel.invokeMethod<void>('sound', sound).ignore();
  }
  if (store.settings.vibration) {
    final buzz = switch (fx) {
      Fx.place || Fx.wrong => HapticFeedback.lightImpact(),
      Fx.solved => HapticFeedback.heavyImpact(),
      _ => HapticFeedback.selectionClick(),
    };
    buzz.ignore();
  }
}
