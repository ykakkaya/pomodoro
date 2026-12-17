import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/focus_sound.dart';

/// Loops the ambient focus sound (white/pink/brown noise, waves).
///
/// Playback keeps going while the screen is locked, so a session started with
/// sound stays with sound. Because the in-app ticker is suspended in the
/// background, every play carries the phase end time and the service silences
/// itself then, so the noise never runs on into a break.
class AmbientSoundService {
  AmbientSoundService() : _player = AudioPlayer(playerId: 'ambient') {
    _player.setReleaseMode(ReleaseMode.loop);
    unawaited(_configureAudio());
  }

  final AudioPlayer _player;
  Timer? _stopTimer;
  FocusSound _current = FocusSound.none;

  Future<void> _configureAudio() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        // iOS has a single, app-wide audio session. `playback` keeps sound
        // going on the lock screen (with the `audio` background mode), and
        // mixing leaves the user's own music playing alongside the noise.
        await AudioPlayer.global.setAudioContext(
          AudioContext(
            iOS: AudioContextIOS(
              category: AVAudioSessionCategory.playback,
              options: const {AVAudioSessionOptions.mixWithOthers},
            ),
          ),
        );
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        await _player.setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              // Keeps the CPU awake while the noise plays, so the stop timer
              // below fires on time with the screen off.
              stayAwake: true,
              usageType: AndroidUsageType.media,
              contentType: AndroidContentType.music,
              // Don't take audio focus: the user's music keeps playing.
              audioFocus: AndroidAudioFocus.none,
            ),
          ),
        );
      }
    } catch (error) {
      debugPrint('Could not configure ambient audio: $error');
    }
  }

  /// Starts (or keeps) [sound] looping at [volume] until [until], then stops
  /// on its own. Switching to another sound restarts playback; calling again
  /// with the same sound only adjusts volume and the stop time.
  Future<void> play(
    FocusSound sound, {
    required double volume,
    DateTime? until,
  }) async {
    final asset = sound.asset;
    if (asset == null) return stop();

    _stopTimer?.cancel();
    _stopTimer = null;
    if (until != null) {
      final left = until.difference(DateTime.now());
      if (left <= Duration.zero) return stop();
      _stopTimer = Timer(left, stop);
    }

    try {
      await _player.setVolume(volume);
      if (_current == sound && _player.state == PlayerState.playing) return;
      _current = sound;
      await _player.stop();
      await _player.play(AssetSource(asset), volume: volume);
    } catch (error) {
      debugPrint('Could not play ambient sound: $error');
    }
  }

  /// Plays [sound] briefly so the user can hear it while choosing.
  Future<void> preview(FocusSound sound, {required double volume}) => play(
    sound,
    volume: volume,
    until: DateTime.now().add(const Duration(seconds: 4)),
  );

  Future<void> setVolume(double volume) async {
    try {
      await _player.setVolume(volume);
    } catch (error) {
      debugPrint('Could not set ambient volume: $error');
    }
  }

  Future<void> stop() async {
    _stopTimer?.cancel();
    _stopTimer = null;
    _current = FocusSound.none;
    try {
      await _player.stop();
    } catch (error) {
      debugPrint('Could not stop ambient sound: $error');
    }
  }

  void dispose() {
    _stopTimer?.cancel();
    _player.dispose();
  }
}

final ambientSoundServiceProvider = Provider<AmbientSoundService>((ref) {
  final service = AmbientSoundService();
  ref.onDispose(service.dispose);
  return service;
});
