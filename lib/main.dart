import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers.dart';
import 'core/services/notification_service.dart';
import 'core/services/prefs_service.dart';
import 'features/settings/settings_state.dart';
import 'features/stats/focus_session.dart';
import 'features/tasks/task_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Surface any framework error on screen instead of a blank white screen,
  // so a release build still shows what went wrong.
  ErrorWidget.builder = (details) => _StartupError(message: '$details');

  try {
    await EasyLocalization.ensureInitialized();
  } catch (e, st) {
    debugPrint('EasyLocalization init failed: $e\n$st');
  }

  // Preload persisted state so the UI renders without a loading flicker.
  // Each load is defensive: a failure must never block app startup.
  final prefs = PrefsService();
  SettingsState initialSettings;
  List<Task> initialTasks;
  bool initialPro;
  bool initialOnboardingComplete;
  String? initialActiveTaskId;
  List<FocusSession> initialSessions;
  try {
    initialSettings = await prefs.loadSettings();
  } catch (_) {
    initialSettings = const SettingsState();
  }
  try {
    initialTasks = await prefs.loadTasks();
  } catch (_) {
    initialTasks = const [];
  }
  try {
    initialPro = await prefs.loadPro();
  } catch (_) {
    initialPro = false;
  }
  try {
    initialOnboardingComplete = await prefs.loadOnboardingComplete();
  } catch (_) {
    initialOnboardingComplete = false;
  }
  try {
    initialActiveTaskId = await prefs.loadActiveTaskId();
  } catch (_) {
    initialActiveTaskId = null;
  }
  try {
    initialSessions = await prefs.loadSessions();
  } catch (_) {
    initialSessions = const [];
  }

  // Set up the local-notification alarm (fires when the app is backgrounded).
  // Must not crash startup if the platform rejects init (permissions, etc.).
  final notifications = NotificationService();
  try {
    await notifications.init();
  } catch (e, st) {
    debugPrint('NotificationService init failed: $e\n$st');
  }

  runApp(
    EasyLocalization(
      supportedLocales: const [
        Locale('tr'),
        Locale('en'),
        Locale('de'),
        Locale('fr'),
      ],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('tr'),
      useOnlyLangCode: true,
      child: ProviderScope(
        overrides: [
          prefsServiceProvider.overrideWithValue(prefs),
          initialSettingsProvider.overrideWithValue(initialSettings),
          initialTasksProvider.overrideWithValue(initialTasks),
          initialProProvider.overrideWithValue(initialPro),
          initialOnboardingCompleteProvider.overrideWithValue(
            initialOnboardingComplete,
          ),
          initialActiveTaskIdProvider.overrideWithValue(initialActiveTaskId),
          initialSessionsProvider.overrideWithValue(initialSessions),
          notificationServiceProvider.overrideWithValue(notifications),
        ],
        child: const MomentumApp(),
      ),
    ),
  );
}

/// Shown in place of the default grey error box (and instead of a blank white
/// screen) when a widget fails to build, so a release build still surfaces the
/// underlying error to the user.
class _StartupError extends StatelessWidget {
  const _StartupError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: ui.TextDirection.ltr,
      child: Container(
        color: const Color(0xFF1C1C1E),
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        child: SingleChildScrollView(
          child: Text(
            message,
            style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 13),
          ),
        ),
      ),
    );
  }
}
