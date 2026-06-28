import 'package:flutter/foundation.dart';

import '../../core/theme/app_accent.dart';

/// Immutable snapshot of all user-configurable timer + appearance settings.
@immutable
class SettingsState {
  const SettingsState({
    this.focusMinutes = 25,
    this.shortBreakMinutes = 5,
    this.longBreakMinutes = 15,
    this.longBreakInterval = 4,
    this.darkMode = false,
    this.accent = AppAccent.purple,
    this.autoStart = false,
  });

  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;

  /// Number of focus sessions before a long break is scheduled.
  final int longBreakInterval;

  final bool darkMode;
  final AppAccent accent;
  final bool autoStart;

  SettingsState copyWith({
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? longBreakInterval,
    bool? darkMode,
    AppAccent? accent,
    bool? autoStart,
  }) {
    return SettingsState(
      focusMinutes: focusMinutes ?? this.focusMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      longBreakInterval: longBreakInterval ?? this.longBreakInterval,
      darkMode: darkMode ?? this.darkMode,
      accent: accent ?? this.accent,
      autoStart: autoStart ?? this.autoStart,
    );
  }
}
