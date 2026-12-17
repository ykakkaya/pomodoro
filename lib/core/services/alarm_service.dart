import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Plays the alarm sound when a focus or break session ends.
///
/// The clip loops so it behaves like a real alarm — it keeps ringing until the
/// user acts on the timer (start/pause/reset/skip) or the safety timeout fires.
class AlarmService {
  AlarmService() : _player = AudioPlayer() {
    _player.setReleaseMode(ReleaseMode.loop);
  }

  final AudioPlayer _player;
  Timer? _autoStop;

  /// Maximum time the alarm is allowed to ring on its own.
  static const _maxRing = Duration(seconds: 60);

  /// Starts looping the alarm. [onAutoStop] fires if the safety timeout silences
  /// the alarm on its own (not when [stop] is called explicitly), letting callers
  /// clear any "ringing" UI state.
  Future<void> play({void Function()? onAutoStop}) async {
    _autoStop?.cancel();
    _autoStop = Timer(_maxRing, () {
      stop();
      onAutoStop?.call();
    });
    await _player.stop();
    await _player.play(AssetSource('sounds/alarm.wav'));
  }

  Future<void> stop() async {
    _autoStop?.cancel();
    _autoStop = null;
    await _player.stop();
  }

  void dispose() {
    _autoStop?.cancel();
    _player.dispose();
  }
}

final alarmServiceProvider = Provider<AlarmService>((ref) {
  final service = AlarmService();
  ref.onDispose(service.dispose);
  return service;
});
