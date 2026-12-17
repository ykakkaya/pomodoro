import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/settings/settings_screen.dart';
import '../features/stats/stats_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../features/timer/timer_screen.dart';
import 'scaffold_with_nav.dart';

/// Root navigator key. Exposed so widgets layered above the routed content
/// (e.g. upgrader's `UpgradeAlert`) can present dialogs through the same
/// navigator that go_router drives.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Single app-wide [GoRouter]. The four tabs live in a
/// [StatefulShellRoute.indexedStack] so each keeps its own navigation state.
final appRouter = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/timer',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          ScaffoldWithNav(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/timer',
              builder: (context, state) => const TimerScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/tasks',
              builder: (context, state) => const TasksScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/stats',
              builder: (context, state) => const StatsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
