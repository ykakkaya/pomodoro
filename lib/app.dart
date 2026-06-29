import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/pro/pro_controller.dart';
import 'features/settings/settings_controller.dart';
import 'features/timer/timer_controller.dart';
import 'routing/app_router.dart';

/// Root widget. Rebuilds theme when the accent/dark-mode settings change and
/// wires go_router + easy_localization into [MaterialApp.router].
///
/// Also observes the app lifecycle so the running timer can hand its alarm off
/// to a scheduled notification when backgrounded and reconcile with the wall
/// clock when it returns to the foreground.
class MomentumApp extends ConsumerStatefulWidget {
  const MomentumApp({super.key});

  @override
  ConsumerState<MomentumApp> createState() => _MomentumAppState();
}

class _MomentumAppState extends ConsumerState<MomentumApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final timer = ref.read(timerProvider.notifier);
    switch (state) {
      case AppLifecycleState.resumed:
        timer.handleForeground();
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        timer.handleBackground();
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    // Keep the Pro controller alive for the app's lifetime so its store
    // purchase-stream subscription catches async/restored purchases.
    ref.watch(proProvider.select((s) => s.isPro));

    return MaterialApp.router(
      title: 'Momentum',
      debugShowCheckedModeBanner: false,
      routerConfig: appRouter,
      theme: AppTheme.light(settings.accent),
      darkTheme: AppTheme.dark(settings.accent),
      themeMode: settings.darkMode ? ThemeMode.dark : ThemeMode.light,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
    );
  }
}
