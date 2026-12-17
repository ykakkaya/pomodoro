import 'package:flutter/foundation.dart';

import '../../core/theme/app_accent.dart';
import 'focus_sound.dart';

/// Immutable snapshot of all user-configurable timer + appearance settings.
@immutable
class SettingsState {
  const SettingsState({
    this.focusMinutes = 10,
    this.shortBreakMinutes = 3,
    this.longBreakMinutes = 10,
    this.longBreakInterval = 4,
    this.darkMode = true,
    this.accent = AppAccent.purple,
    this.autoStart = false,
    this.dailyGoal = 4,
    this.focusSound = FocusSound.none,
    this.focusSoundVolume = 0.5,
  });

  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;

  /// Number of focus sessions before a long break is scheduled.
  final int longBreakInterval;

  final bool darkMode;
  final AppAccent accent;
  final bool autoStart;

  /// Pomodoros per day that count toward the streak.
  final int dailyGoal;

  /// Ambient sound looped while a focus session runs.
  final FocusSound focusSound;

  /// 0.0 – 1.0.
  final double focusSoundVolume;

  SettingsState copyWith({
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? longBreakInterval,
    bool? darkMode,
    AppAccent? accent,
    bool? autoStart,
    int? dailyGoal,
    FocusSound? focusSound,
    double? focusSoundVolume,
  }) {
    return SettingsState(
      focusMinutes: focusMinutes ?? this.focusMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      longBreakInterval: longBreakInterval ?? this.longBreakInterval,
      darkMode: darkMode ?? this.darkMode,
      accent: accent ?? this.accent,
      autoStart: autoStart ?? this.autoStart,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      focusSound: focusSound ?? this.focusSound,
      focusSoundVolume: focusSoundVolume ?? this.focusSoundVolume,
    );
  }
}
