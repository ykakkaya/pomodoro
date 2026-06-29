import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers.dart';
import 'core/services/notification_service.dart';
import 'core/services/prefs_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();

  // Preload persisted state so the UI renders without a loading flicker.
  final prefs = PrefsService();
  final initialSettings = await prefs.loadSettings();
  final initialTasks = await prefs.loadTasks();
  final initialPro = await prefs.loadPro();

  // Set up the local-notification alarm (fires when the app is backgrounded).
  final notifications = NotificationService();
  await notifications.init();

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
          notificationServiceProvider.overrideWithValue(notifications),
        ],
        child: const MomentumApp(),
      ),
    ),
  );
}
