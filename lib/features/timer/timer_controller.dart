import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';
import '../settings/settings_state.dart';
import '../tasks/tasks_controller.dart';
import 'timer_state.dart';

/// Drives the pomodoro cycle: focus → (short break × N-1) → long break → repeat.
///
/// Durations come from [settingsProvider]; when the user changes a duration
/// while the timer is idle, the current phase is re-synced. Finishing a focus
/// session logs a pomodoro against the active task.
class TimerController extends Notifier<TimerState> {
  Timer? _ticker;

  @override
  TimerState build() {
    final settings = ref.read(settingsProvider);

    // Re-sync the idle phase length when durations change in Settings.
    ref.listen<SettingsState>(settingsProvider, (prev, next) {
      if (!state.isRunning) {
        final total = _durationFor(state.phase, next);
        state = state.copyWith(
          totalSeconds: total,
          timeLeft: total,
          longBreakInterval: next.longBreakInterval,
        );
      } else if (prev?.longBreakInterval != next.longBreakInterval) {
        state = state.copyWith(longBreakInterval: next.longBreakInterval);
      }
    });

    ref.onDispose(() => _ticker?.cancel());

    final total = _durationFor(TimerPhase.focus, settings);
    return TimerState(
      phase: TimerPhase.focus,
      timeLeft: total,
      totalSeconds: total,
      isRunning: false,
      completedFocusSessions: 0,
      longBreakInterval: settings.longBreakInterval,
    );
  }

  int _durationFor(TimerPhase phase, SettingsState s) {
    return switch (phase) {
      TimerPhase.focus => s.focusMinutes * 60,
      TimerPhase.shortBreak => s.shortBreakMinutes * 60,
      TimerPhase.longBreak => s.longBreakMinutes * 60,
    };
  }

  void toggle() => state.isRunning ? pause() : start();

  void start() {
    if (state.isRunning) return;
    state = state.copyWith(isRunning: true);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void pause() {
    _ticker?.cancel();
    _ticker = null;
    state = state.copyWith(isRunning: false);
  }

  /// Restarts the current phase from the top.
  void reset() {
    _ticker?.cancel();
    _ticker = null;
    final total = _durationFor(state.phase, ref.read(settingsProvider));
    state = state.copyWith(
      isRunning: false,
      timeLeft: total,
      totalSeconds: total,
    );
  }

  /// Jumps to the next phase without crediting the current one.
  void skip() {
    _ticker?.cancel();
    _ticker = null;
    _transition(credited: false);
  }

  void _tick() {
    if (state.timeLeft <= 1) {
      _ticker?.cancel();
      _ticker = null;
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.alert);
      _transition(credited: true);
    } else {
      state = state.copyWith(timeLeft: state.timeLeft - 1);
    }
  }

  void _transition({required bool credited}) {
    final settings = ref.read(settingsProvider);
    var completed = state.completedFocusSessions;
    TimerPhase next;

    if (state.phase == TimerPhase.focus) {
      if (credited) {
        completed += 1;
        ref.read(tasksProvider.notifier).logPomodoro();
      }
      final interval = settings.longBreakInterval;
      final isLong = credited && interval > 0 && completed % interval == 0;
      next = isLong ? TimerPhase.longBreak : TimerPhase.shortBreak;
    } else {
      next = TimerPhase.focus;
    }

    final total = _durationFor(next, settings);
    state = TimerState(
      phase: next,
      timeLeft: total,
      totalSeconds: total,
      isRunning: settings.autoStart,
      completedFocusSessions: completed,
      longBreakInterval: settings.longBreakInterval,
    );

    if (settings.autoStart) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }
}

final timerProvider =
    NotifierProvider<TimerController, TimerState>(TimerController.new);
