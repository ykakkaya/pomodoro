import 'package:flutter/foundation.dart';

enum TimerPhase { focus, shortBreak, longBreak }

/// Immutable snapshot of the running pomodoro timer.
@immutable
class TimerState {
  const TimerState({
    required this.phase,
    required this.timeLeft,
    required this.totalSeconds,
    required this.isRunning,
    required this.completedFocusSessions,
    required this.longBreakInterval,
  });

  final TimerPhase phase;

  /// Remaining seconds in the current phase.
  final int timeLeft;

  /// Full length of the current phase, used to draw the progress ring.
  final int totalSeconds;

  final bool isRunning;

  /// Total focus sessions finished (credited) since launch.
  final int completedFocusSessions;

  final int longBreakInterval;

  /// Fraction of the current phase elapsed, 0.0 → 1.0.
  double get progress =>
      totalSeconds == 0 ? 0 : (totalSeconds - timeLeft) / totalSeconds;

  /// How many focus sessions are done within the current long-break cycle.
  int get cyclePosition => longBreakInterval == 0
      ? 0
      : completedFocusSessions % longBreakInterval;

  String get formatted {
    final m = (timeLeft ~/ 60).toString().padLeft(2, '0');
    final s = (timeLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  TimerState copyWith({
    TimerPhase? phase,
    int? timeLeft,
    int? totalSeconds,
    bool? isRunning,
    int? completedFocusSessions,
    int? longBreakInterval,
  }) {
    return TimerState(
      phase: phase ?? this.phase,
      timeLeft: timeLeft ?? this.timeLeft,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      isRunning: isRunning ?? this.isRunning,
      completedFocusSessions:
          completedFocusSessions ?? this.completedFocusSessions,
      longBreakInterval: longBreakInterval ?? this.longBreakInterval,
    );
  }
}
