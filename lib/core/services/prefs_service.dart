import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../features/settings/focus_sound.dart';
import '../../features/settings/settings_state.dart';
import '../../features/stats/focus_session.dart';
import '../../features/tasks/task_model.dart';
import '../theme/app_accent.dart';

/// Thin wrapper around [SharedPreferencesAsync] (the current recommended
/// shared_preferences API, since 2.3.0) that knows how to (de)serialise the
/// app's persisted state: timer settings and the task list.
class PrefsService {
  PrefsService([SharedPreferencesAsync? prefs])
    : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  // Keys
  static const _kFocus = 'focus_minutes';
  static const _kShort = 'short_break_minutes';
  static const _kLong = 'long_break_minutes';
  static const _kInterval = 'long_break_interval';
  static const _kDark = 'dark_mode';
  static const _kAccent = 'accent';
  static const _kAutoStart = 'auto_start';
  static const _kTasks = 'tasks';
  static const _kPro = 'pro_unlocked';
  static const _kOnboarding = 'onboarding_complete';
  static const _kDailyGoal = 'daily_goal';
  static const _kFocusSound = 'focus_sound';
  static const _kFocusSoundVolume = 'focus_sound_volume';
  static const _kActiveTask = 'active_task_id';
  static const _kSessions = 'focus_sessions';

  Future<SettingsState> loadSettings() async {
    return SettingsState(
      focusMinutes: await _prefs.getInt(_kFocus) ?? 10,
      shortBreakMinutes: await _prefs.getInt(_kShort) ?? 3,
      longBreakMinutes: await _prefs.getInt(_kLong) ?? 10,
      longBreakInterval: await _prefs.getInt(_kInterval) ?? 4,
      darkMode: await _prefs.getBool(_kDark) ?? true,
      accent: AppAccent.fromName(await _prefs.getString(_kAccent)),
      autoStart: await _prefs.getBool(_kAutoStart) ?? false,
      dailyGoal: await _prefs.getInt(_kDailyGoal) ?? 4,
      focusSound: FocusSound.fromName(await _prefs.getString(_kFocusSound)),
      focusSoundVolume: await _prefs.getDouble(_kFocusSoundVolume) ?? 0.5,
    );
  }

  Future<void> saveSettings(SettingsState s) async {
    await _prefs.setInt(_kFocus, s.focusMinutes);
    await _prefs.setInt(_kShort, s.shortBreakMinutes);
    await _prefs.setInt(_kLong, s.longBreakMinutes);
    await _prefs.setInt(_kInterval, s.longBreakInterval);
    await _prefs.setBool(_kDark, s.darkMode);
    await _prefs.setString(_kAccent, s.accent.name);
    await _prefs.setBool(_kAutoStart, s.autoStart);
    await _prefs.setInt(_kDailyGoal, s.dailyGoal);
    await _prefs.setString(_kFocusSound, s.focusSound.name);
    await _prefs.setDouble(_kFocusSoundVolume, s.focusSoundVolume);
  }

  /// Whether the Pro entitlement has been unlocked on this device. Cached
  /// locally so the app starts unlocked instantly; the store's purchase
  /// stream remains the source of truth and re-confirms on launch/restore.
  Future<bool> loadPro() async => await _prefs.getBool(_kPro) ?? false;

  Future<void> savePro(bool value) async => _prefs.setBool(_kPro, value);

  /// Whether the user has completed (or skipped) the first-launch onboarding.
  Future<bool> loadOnboardingComplete() async =>
      await _prefs.getBool(_kOnboarding) ?? false;

  Future<void> saveOnboardingComplete(bool value) async =>
      _prefs.setBool(_kOnboarding, value);

  Future<List<Task>> loadTasks() async {
    final raw = await _prefs.getString(_kTasks);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => Task.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveTasks(List<Task> tasks) async {
    final raw = jsonEncode(tasks.map((t) => t.toJson()).toList());
    await _prefs.setString(_kTasks, raw);
  }

  /// The task the user last picked for the timer, so the choice survives an
  /// app restart.
  Future<String?> loadActiveTaskId() async => _prefs.getString(_kActiveTask);

  Future<void> saveActiveTaskId(String? id) async => id == null
      ? _prefs.remove(_kActiveTask)
      : _prefs.setString(_kActiveTask, id);

  Future<List<FocusSession>> loadSessions() async {
    final raw = await _prefs.getString(_kSessions);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => FocusSession.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveSessions(List<FocusSession> sessions) async {
    final raw = jsonEncode(sessions.map((s) => s.toJson()).toList());
    await _prefs.setString(_kSessions, raw);
  }
}
