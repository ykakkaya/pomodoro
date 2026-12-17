import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/settings/settings_state.dart';
import '../features/stats/focus_session.dart';
import '../features/tasks/task_model.dart';
import 'services/prefs_service.dart';
import 'services/purchase_service.dart';

/// The shared [PrefsService] instance. Overridden in `main()` once
/// SharedPreferences has been initialised.
final prefsServiceProvider = Provider<PrefsService>(
  (ref) => throw UnimplementedError('prefsServiceProvider must be overridden'),
);

/// Settings loaded from disk before the app starts. Overridden in `main()` so
/// the UI can render its initial state synchronously (no loading flicker).
final initialSettingsProvider = Provider<SettingsState>(
  (ref) =>
      throw UnimplementedError('initialSettingsProvider must be overridden'),
);

/// Tasks loaded from disk before the app starts. Overridden in `main()`.
final initialTasksProvider = Provider<List<Task>>(
  (ref) => throw UnimplementedError('initialTasksProvider must be overridden'),
);

/// The shared [PurchaseService] instance for in-app purchases.
final purchaseServiceProvider = Provider<PurchaseService>(
  (ref) => PurchaseService(),
);

/// Whether Pro was unlocked on a previous run, read from disk before the app
/// starts. Overridden in `main()` so the Pro controller initialises without an
/// async loading state. The store purchase stream still re-confirms at runtime.
final initialProProvider = Provider<bool>(
  (ref) => throw UnimplementedError('initialProProvider must be overridden'),
);

/// Whether onboarding was already completed (or skipped), read from disk
/// before the app starts. Overridden in `main()`.
final initialOnboardingCompleteProvider = Provider<bool>(
  (ref) => throw UnimplementedError(
    'initialOnboardingCompleteProvider must be overridden',
  ),
);

/// The task picked for the timer on a previous run, read from disk before the
/// app starts. Overridden in `main()`.
final initialActiveTaskIdProvider = Provider<String?>(
  (ref) => throw UnimplementedError(
    'initialActiveTaskIdProvider must be overridden',
  ),
);

/// The focus-session log read from disk before the app starts. Overridden in
/// `main()`.
final initialSessionsProvider = Provider<List<FocusSession>>(
  (ref) =>
      throw UnimplementedError('initialSessionsProvider must be overridden'),
);
