import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/settings/settings_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../features/timer/timer_screen.dart';
import 'scaffold_with_nav.dart';

final _rootKey = GlobalKey<NavigatorState>();

/// Single app-wide [GoRouter]. The three tabs live in a
/// [StatefulShellRoute.indexedStack] so each keeps its own navigation state.
final appRouter = GoRouter(
  navigatorKey: _rootKey,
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
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
