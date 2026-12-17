import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the out-of-app countdown surfaces show: the iOS Live Activity (lock
/// screen + Dynamic Island) and the Android home-screen widget.
@immutable
class LiveCountdown {
  const LiveCountdown({
    required this.phase,
    required this.phaseLabel,
    required this.statusLabel,
    required this.finishedLabel,
    required this.taskTitle,
    required this.running,
    required this.endsAt,
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.accentArgb,
  });

  /// `focus`, `shortBreak` or `longBreak`.
  final String phase;
  final String phaseLabel;

  /// Localized "Paused" / "Ready" text shown when the timer is not running.
  final String statusLabel;

  /// Shown once a running phase has reached zero while the app is not around
  /// to move on to the next phase ("Focus complete!").
  final String finishedLabel;
  final String? taskTitle;
  final bool running;

  /// When the running phase ends. The native side renders a self-updating
  /// countdown to it, so no Dart code needs to run while backgrounded.
  final DateTime? endsAt;
  final int remainingSeconds;
  final int totalSeconds;

  /// The app's accent color (ARGB), so the native surfaces match the theme.
  final int accentArgb;

  /// A phase that is running or was paused midway. A fresh, untouched phase
  /// is "idle": the Live Activity is dismissed, the widget shows "Ready".
  bool get inProgress => running || remainingSeconds < totalSeconds;

  Map<String, Object?> toMap() => {
    'phase': phase,
    'phaseLabel': phaseLabel,
    'statusLabel': statusLabel,
    'finishedLabel': finishedLabel,
    'taskTitle': taskTitle,
    'running': running,
    'endsAtMs': endsAt?.millisecondsSinceEpoch,
    'remainingSeconds': remainingSeconds,
    'totalSeconds': totalSeconds,
    'inProgress': inProgress,
    'accentArgb': accentArgb,
  };
}

/// Bridges timer state to the native countdown surfaces over a method channel.
/// Every call is best-effort: a platform without an implementation (tests,
/// desktop) or an OS refusal never affects the timer itself.
class LiveCountdownService {
  static const _channel = MethodChannel('nova/live_countdown');

  Future<void> update(LiveCountdown countdown) async {
    try {
      await _channel.invokeMethod<void>('update', countdown.toMap());
    } on MissingPluginException {
      // No native side on this platform.
    } catch (error) {
      debugPrint('Live countdown update failed: $error');
    }
  }
}

final liveCountdownServiceProvider = Provider<LiveCountdownService>(
  (ref) => LiveCountdownService(),
);
