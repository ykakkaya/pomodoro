import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/alarm_service.dart';
import '../../core/services/ambient_sound_service.dart';
import '../../core/services/live_countdown_service.dart';
import '../../core/services/notification_service.dart';
import '../settings/settings_controller.dart';
import '../settings/settings_state.dart';
import '../stats/focus_session.dart';
import '../stats/stats_controller.dart';
import '../tasks/tasks_controller.dart';
import 'timer_state.dart';

/// Drives the pomodoro cycle: focus → (short break × N-1) → long break → repeat.
///
/// Durations come from [settingsProvider]; when the user changes a duration
/// while the timer is idle, the current phase is re-synced. Finishing a focus
/// session logs a pomodoro against the active task and records it in the
/// statistics log. State changes are mirrored to the ambient focus sound and
/// to the native countdown surfaces (Live Activity / home-screen widget).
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

    // Sound choice or volume changed in Settings: apply it to a running
    // session right away.
    ref.listen<SettingsState>(settingsProvider, (prev, next) {
      if (prev?.focusSound != next.focusSound ||
          prev?.focusSoundVolume != next.focusSoundVolume) {
        _syncAmbient(force: true);
      }
      if (prev?.accent != next.accent) _publishLive();
    });

    // Keep the Live Activity / widget in step with the timer and the task it
    // works on. Only meaningful changes are sent, never the per-second ticks.
    listenSelf((_, _) {
      _syncAmbient();
      _publishLive();
    });
    ref.listen(activeTaskProvider, (_, _) => _publishLive());

    ref.onDispose(() => _ticker?.cancel());

    // Replace whatever the widget / Live Activity still shows from a previous
    // run once the initial state below is in place.
    Future.microtask(_publishLive);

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

  /// Ambient sound plays exactly while a focus phase runs.
  bool? _ambientOn;

  void _syncAmbient({bool force = false}) {
    final settings = ref.read(settingsProvider);
    final on = state.phase == TimerPhase.focus && state.isRunning;
    if (!force && on == _ambientOn) return;
    _ambientOn = on;
    final ambient = ref.read(ambientSoundServiceProvider);
    if (on) {
      unawaited(
        ambient.play(
          settings.focusSound,
          volume: settings.focusSoundVolume,
          until:
              _endsAt ?? DateTime.now().add(Duration(seconds: state.timeLeft)),
        ),
      );
    } else {
      unawaited(ambient.stop());
    }
  }

  /// Plays a short sample of the chosen sound from Settings — unless a focus
  /// session is running, in which case the live sound already reflects it.
  void previewFocusSound() {
    if (state.phase == TimerPhase.focus && state.isRunning) return;
    final settings = ref.read(settingsProvider);
    unawaited(
      ref
          .read(ambientSoundServiceProvider)
          .preview(settings.focusSound, volume: settings.focusSoundVolume),
    );
  }

  String? _lastLiveSignature;

  void _publishLive() {
    final running = state.isRunning;
    final task = state.phase == TimerPhase.focus
        ? ref.read(activeTaskProvider)?.title
        : null;
    // While running the end time fully describes the countdown; while paused
    // or idle the frozen remaining time does.
    final accent = ref.read(settingsProvider).accent.value;
    final signature = [
      accent,
      state.phase.name,
      running,
      if (!running) state.timeLeft,
      state.totalSeconds,
      task,
      state.isAlarmRinging,
    ].join('|');
    if (signature == _lastLiveSignature) return;
    _lastLiveSignature = signature;

    final fresh = state.timeLeft == state.totalSeconds;
    unawaited(
      ref
          .read(liveCountdownServiceProvider)
          .update(
            LiveCountdown(
              phase: state.phase.name,
              phaseLabel: _phaseTitle(state.phase),
              statusLabel: (fresh ? 'live.ready' : 'live.paused').tr(),
              finishedLabel:
                  (state.phase == TimerPhase.focus
                          ? 'notif.focusDone.title'
                          : 'notif.breakDone.title')
                      .tr(),
              taskTitle: task,
              running: running,
              endsAt: running
                  ? _endsAt ??
                        DateTime.now().add(Duration(seconds: state.timeLeft))
                  : null,
              remainingSeconds: state.timeLeft,
              totalSeconds: state.totalSeconds,
              accentArgb: accent,
            ),
          ),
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
    final task = state.phase == TimerPhase.focus
        ? ref.read(activeTaskProvider)?.title
        : null;
    unawaited(
      notifications.showCountdown(
        end: end,
        title: _phaseTitle(state.phase),
        body: task,
      ),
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
      final endedAt = _endsAt ?? DateTime.now();
      final justEnded = DateTime.now().difference(endedAt) < _lateAlarmWindow;
      _endsAt = null;
      if (justEnded) {
        HapticFeedback.mediumImpact();
        ref.read(alarmServiceProvider).play(onAutoStop: _clearAlarmRinging);
      }
      _transition(credited: true, alarmRinging: justEnded, endedAt: endedAt);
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
      _transition(credited: true, alarmRinging: true, endedAt: DateTime.now());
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

  /// Moves to the next phase. [endedAt] is when a credited focus session
  /// actually finished — possibly well in the past when it ended while the app
  /// was backgrounded — and decides which day it counts toward.
  void _transition({
    required bool credited,
    bool alarmRinging = false,
    DateTime? endedAt,
  }) {
    final settings = ref.read(settingsProvider);
    var completed = state.completedFocusSessions;
    TimerPhase next;

    if (state.phase == TimerPhase.focus) {
      if (credited) {
        completed += 1;
        final task = ref.read(tasksProvider.notifier).logPomodoro();
        ref
            .read(statsProvider.notifier)
            .record(
              FocusSession(
                endedAt: endedAt ?? DateTime.now(),
                durationSeconds: state.totalSeconds,
                taskId: task?.id,
                taskTitle: task?.title,
              ),
            );
      }
      final interval = settings.longBreakInterval;
      final isLong = credited && interval > 0 && completed % interval == 0;
      next = isLong ? TimerPhase.longBreak : TimerPhase.shortBreak;
    } else {
      next = TimerPhase.focus;
    }

    final total = _durationFor(next, settings);
    // Set before publishing the new state so the ambient sound and the live
    // countdown read the real end time.
    _endsAt = settings.autoStart
        ? DateTime.now().add(Duration(seconds: total))
        : null;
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
      _scheduleEndAlarm(_endsAt!);
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }
}

final timerProvider = NotifierProvider<TimerController, TimerState>(
  TimerController.new,
);
