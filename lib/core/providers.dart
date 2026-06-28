import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/settings/settings_state.dart';
import '../features/tasks/task_model.dart';
import 'services/prefs_service.dart';

/// The shared [PrefsService] instance. Overridden in `main()` once
/// SharedPreferences has been initialised.
final prefsServiceProvider = Provider<PrefsService>(
  (ref) => throw UnimplementedError('prefsServiceProvider must be overridden'),
);

/// Settings loaded from disk before the app starts. Overridden in `main()` so
/// the UI can render its initial state synchronously (no loading flicker).
final initialSettingsProvider = Provider<SettingsState>(
  (ref) => throw UnimplementedError('initialSettingsProvider must be overridden'),
);

/// Tasks loaded from disk before the app starts. Overridden in `main()`.
final initialTasksProvider = Provider<List<Task>>(
  (ref) => throw UnimplementedError('initialTasksProvider must be overridden'),
);
