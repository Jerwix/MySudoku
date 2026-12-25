import 'package:flutter/services.dart';

import 'game.dart';
import 'platform/platform.dart';
import 'store.dart';

/// Sound and vibration for the result of a tap, as set by the player.
void feedback(Fx fx) {
  if (fx == Fx.none) return;
  if (store.settings.sound) {
    playSound(switch (fx) {
      Fx.place => 1,
      Fx.solved => 2,
      _ => 0,
    });
  }
  if (canVibrate && store.settings.vibration) {
    final buzz = switch (fx) {
      Fx.place || Fx.wrong => HapticFeedback.lightImpact(),
      Fx.solved => HapticFeedback.heavyImpact(),
      _ => HapticFeedback.selectionClick(),
    };
    buzz.ignore();
  }
}
