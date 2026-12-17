import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/app_accent.dart';
import 'focus_sound.dart';
import 'settings_state.dart';

/// Holds the user's settings and persists every change to disk.
///
/// The initial state is read synchronously from [initialSettingsProvider]
/// (preloaded in `main()`), so there is no async loading state in the UI.
class SettingsController extends Notifier<SettingsState> {
  @override
  SettingsState build() => ref.read(initialSettingsProvider);

  void _update(SettingsState next) {
    state = next;
    // Fire-and-forget persistence; writes are serialised by the platform.
    ref.read(prefsServiceProvider).saveSettings(next);
  }

  void setFocusMinutes(int v) => _update(state.copyWith(focusMinutes: v));
  void setShortBreakMinutes(int v) =>
      _update(state.copyWith(shortBreakMinutes: v));
  void setLongBreakMinutes(int v) =>
      _update(state.copyWith(longBreakMinutes: v));
  void setLongBreakInterval(int v) =>
      _update(state.copyWith(longBreakInterval: v));
  void setDarkMode(bool v) => _update(state.copyWith(darkMode: v));
  void setAccent(AppAccent v) => _update(state.copyWith(accent: v));
  void setAutoStart(bool v) => _update(state.copyWith(autoStart: v));
  void setDailyGoal(int v) => _update(state.copyWith(dailyGoal: v));
  void setFocusSound(FocusSound v) => _update(state.copyWith(focusSound: v));
  void setFocusSoundVolume(double v) =>
      _update(state.copyWith(focusSoundVolume: v.clamp(0.0, 1.0)));
}

final settingsProvider = NotifierProvider<SettingsController, SettingsState>(
  SettingsController.new,
);
