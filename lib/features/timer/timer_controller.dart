import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/alarm_service.dart';
import '../../core/services/notification_service.dart';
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
  /// How long after a phase ended returning to the app still counts as
  /// "arriving at the alarm", and so still rings in-app.
  static const _lateAlarmWindow = Duration(minutes: 1);

  Timer? _ticker;

  /// Wall-clock instant the running phase ends. Used to stay accurate across
  /// app backgrounding (where the periodic ticker is suspended) and to schedule
  /// the background alarm notification. Null whenever the timer is not running.
  DateTime? _endsAt;

  /// Seconds left in the running phase, derived from the wall clock so the
  /// display self-corrects after the app was backgrounded.
  int _remaining() {
    final end = _endsAt;
    if (end == null) return state.timeLeft;
    final ms = end.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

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
    ref.read(alarmServiceProvider).stop();
    _endsAt = DateTime.now().add(Duration(seconds: state.timeLeft));
    state = state.copyWith(isRunning: true, isAlarmRinging: false);
    _scheduleEndAlarm(_endsAt!);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void pause() {
    ref.read(alarmServiceProvider).stop();
    ref.read(notificationServiceProvider)
      ..cancel()
      ..cancelCountdown();
    _ticker?.cancel();
    _ticker = null;
    state = state.copyWith(
      timeLeft: _remaining(),
      isRunning: false,
      isAlarmRinging: false,
    );
    _endsAt = null;
  }

  /// Restarts the current phase from the top.
  void reset() {
    ref.read(alarmServiceProvider).stop();
    ref.read(notificationServiceProvider)
      ..cancel()
      ..cancelCountdown();
    _ticker?.cancel();
    _ticker = null;
    _endsAt = null;
    final total = _durationFor(state.phase, ref.read(settingsProvider));
    state = state.copyWith(
      isRunning: false,
      timeLeft: total,
      totalSeconds: total,
      isAlarmRinging: false,
    );
  }

  /// Jumps to the next phase without crediting the current one.
  void skip() {
    ref.read(alarmServiceProvider).stop();
    ref.read(notificationServiceProvider)
      ..cancel()
      ..cancelCountdown();
    _ticker?.cancel();
    _ticker = null;
    _endsAt = null;
    _transition(credited: false);
  }

  /// Suspends the in-app ticker and hands the alarm to the OS so it still fires
  /// while the app is backgrounded or the screen is locked. Also surfaces a
  /// persistent, silently-updating notification so the countdown stays visible
  /// (Android's native chronometer keeps it ticking with no Dart code running).
  void handleBackground() {
    final end = _endsAt;
    if (!state.isRunning || end == null) return;
    _ticker?.cancel();
    _ticker = null;
    final notifications = ref.read(notificationServiceProvider);
    // Re-submit the same notification id as a safeguard. The alarm is already
    // registered in [start], which is what makes an immediate screen lock safe.
    _scheduleEndAlarm(end);
    unawaited(
      notifications.showCountdown(end: end, title: _phaseTitle(state.phase)),
    );
  }

  /// Registers the operating-system alarm as soon as a phase begins. Waiting
  /// for a lifecycle callback here is unreliable: Android may suspend Flutter
  /// before an async callback started during screen lock reaches the platform.
  void _scheduleEndAlarm(DateTime end) {
    final endingFocus = state.phase == TimerPhase.focus;
    unawaited(
      ref
          .read(notificationServiceProvider)
          .schedule(
            when: end,
            title:
                (endingFocus
                        ? 'notif.focusDone.title'
                        : 'notif.breakDone.title')
                    .tr(),
            body:
                (endingFocus ? 'notif.focusDone.body' : 'notif.breakDone.body')
                    .tr(),
          ),
    );
  }

  String _phaseTitle(TimerPhase phase) => switch (phase) {
    TimerPhase.focus => 'phase.focus',
    TimerPhase.shortBreak => 'phase.shortBreak',
    TimerPhase.longBreak => 'phase.longBreak',
  }.tr();

  /// Reconciles with the wall clock when the app returns to the foreground and
  /// cancels the (now redundant) scheduled notification and countdown.
  void handleForeground() {
    ref.read(notificationServiceProvider)
      ..cancel()
      ..cancelCountdown();
    if (!state.isRunning) return;
    if (_remaining() <= 0) {
      // Phase ended while backgrounded — the OS notification already alarmed,
      // and the cancel above just silenced it. Take over in-app when the user
      // is coming back right as it ended, so the cue is never lost if the
      // system suppressed the notification (permission revoked, OEM battery
      // manager, Do Not Disturb). Returning long after the fact stays silent.
      final endedAgo = DateTime.now().difference(_endsAt ?? DateTime.now());
      final justEnded = endedAgo < _lateAlarmWindow;
      _endsAt = null;
      if (justEnded) {
        HapticFeedback.mediumImpact();
        ref.read(alarmServiceProvider).play(onAutoStop: _clearAlarmRinging);
      }
      _transition(credited: true, alarmRinging: justEnded);
    } else {
      state = state.copyWith(timeLeft: _remaining());
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  void _tick() {
    final remaining = _remaining();
    if (remaining <= 0) {
      _ticker?.cancel();
      _ticker = null;
      _endsAt = null;
      final notifications = ref.read(notificationServiceProvider);
      unawaited(notifications.cancel());
      unawaited(notifications.cancelCountdown());
      HapticFeedback.mediumImpact();
      ref.read(alarmServiceProvider).play(onAutoStop: _clearAlarmRinging);
      _transition(credited: true, alarmRinging: true);
    } else if (remaining != state.timeLeft) {
      state = state.copyWith(timeLeft: remaining);
    }
  }

  /// Silences a ringing alarm without otherwise touching the timer — wired to
  /// tapping the countdown ring while the alarm sounds.
  void dismissAlarm() {
    if (!state.isAlarmRinging) return;
    ref.read(alarmServiceProvider).stop();
    state = state.copyWith(isAlarmRinging: false);
  }

  /// Clears the ringing flag when the alarm stops itself via its safety timeout.
  void _clearAlarmRinging() {
    if (state.isAlarmRinging) {
      state = state.copyWith(isAlarmRinging: false);
    }
  }

  void _transition({required bool credited, bool alarmRinging = false}) {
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
      isAlarmRinging: alarmRinging,
    );

    if (settings.autoStart) {
      _endsAt = DateTime.now().add(Duration(seconds: total));
      _scheduleEndAlarm(_endsAt!);
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } else {
      _endsAt = null;
    }
  }
}

final timerProvider = NotifierProvider<TimerController, TimerState>(
  TimerController.new,
);
