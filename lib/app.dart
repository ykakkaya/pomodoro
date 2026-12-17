import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:upgrader/upgrader.dart';

import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/onboarding_controller.dart';
import 'features/onboarding/onboarding_screen.dart';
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
  /// Cached upgrader, rebuilt only when the app language changes so the update
  /// dialog matches the user's selected locale (which may differ from the OS
  /// locale) without re-triggering store lookups on every frame.
  Upgrader? _upgrader;
  String? _upgraderLanguage;

  Upgrader _upgraderFor(String languageCode) {
    if (_upgrader == null || _upgraderLanguage != languageCode) {
      _upgraderLanguage = languageCode;
      _upgrader = Upgrader(
        messages: UpgraderMessages(code: languageCode),
        durationUntilAlertAgain: const Duration(days: 3),
      );
    }
    return _upgrader!;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Requested here rather than during startup: each request blocks until the
    // user answers the system prompt, so asking before the first frame would
    // hang the app on a blank screen behind the dialog.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(notificationServiceProvider).requestPermissions());
    });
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
    final onboardingComplete = ref.watch(onboardingProvider);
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
      // easy_localization still ships flutter_localizations' legacy Material
      // delegates, whose types don't match material_ui's MaterialLocalizations.
      // Add material_ui's own delegates so built-in Material strings (dialog
      // buttons, tooltips, the upgrader prompt) follow the selected locale.
      localizationsDelegates: [
        ...context.localizationDelegates,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      // Layer the store-update prompt below MaterialApp so it can present its
      // dialog through go_router's root navigator. Onboarding is shown in
      // place of the routed content (rather than as a go_router route) until
      // completed, so it shares the same theme/localization for free.
      builder: (context, child) => UpgradeAlert(
        upgrader: _upgraderFor(context.locale.languageCode),
        navigatorKey: rootNavigatorKey,
        child: onboardingComplete
            ? (child ?? const SizedBox.shrink())
            : const OnboardingScreen(),
      ),
    );
  }
}
