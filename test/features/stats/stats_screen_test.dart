import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/providers.dart';
import 'package:pomodoro/features/settings/settings_state.dart';
import 'package:pomodoro/features/stats/focus_session.dart';
import 'package:pomodoro/features/stats/stats_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [days] days of history with [perDay] sessions each, newest today.
List<FocusSession> _history(int days, int perDay) {
  final now = DateTime.now();
  return [
    for (var d = 0; d < days; d++)
      for (var i = 0; i < perDay; i++)
        FocusSession(
          endedAt: DateTime(now.year, now.month, now.day - d, 8 + i),
          durationSeconds: 25 * 60,
          taskTitle: 'Task',
        ),
  ];
}

Future<void> _pumpStats(
  WidgetTester tester,
  List<FocusSession> sessions,
) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    EasyLocalization(
      supportedLocales: const [Locale('en')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('en'),
      saveLocale: false,
      useOnlyLangCode: true,
      child: ProviderScope(
        overrides: [
          initialSessionsProvider.overrideWithValue(sessions),
          initialSettingsProvider.overrideWithValue(const SettingsState()),
          initialTasksProvider.overrideWithValue(const []),
        ],
        child: Builder(
          builder: (context) => MaterialApp(
            localizationsDelegates: [
              ...context.localizationDelegates,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: context.supportedLocales,
            locale: context.locale,
            home: const StatsScreen(),
          ),
        ),
      ),
    ),
  );
  // Translations are read from the asset bundle with real I/O, which fake
  // test time never waits for; give it real time until the screen is built.
  for (var i = 0; i < 100 && find.byType(StatsScreen).evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(find.byType(StatsScreen), findsOneWidget);
}

/// The footer spinner shown while older history pages remain.
final _loadingFooter = find.byWidgetPredicate(
  (w) => w is CircularProgressIndicator && w.value == null,
);

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  // rootBundle caches the translation file's Future, which would then belong
  // to the previous test's fake-async zone and never complete in the next.
  setUp(rootBundle.clear);

  testWidgets('shows the empty state without history', (tester) async {
    await _pumpStats(tester, const []);
    expect(find.text('No sessions yet'), findsOneWidget);
    expect(find.text('History'), findsNothing);
  });

  testWidgets('pages through a long history to the oldest session', (
    tester,
  ) async {
    // 240 sessions — twelve pages of 20.
    final sessions = _history(60, 4);
    await _pumpStats(tester, sessions);
    expect(tester.takeException(), isNull);

    final oldestDay = DateTime.now().subtract(const Duration(days: 59));
    final oldestLabel = DateFormat.MMMEd(
      'en',
    ).format(DateTime(oldestDay.year, oldestDay.month, oldestDay.day));

    // Not built up front: only the first page is loaded.
    expect(find.text(oldestLabel, skipOffstage: false), findsNothing);

    // Scrolling keeps loading pages until the oldest day appears.
    await tester.scrollUntilVisible(
      find.text(oldestLabel),
      800,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 400,
      duration: const Duration(milliseconds: 1),
    );
    expect(find.text(oldestLabel), findsOneWidget);

    // At the very end nothing is left to load.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -4000));
    await tester.pump();
    await tester.pump();
    expect(_loadingFooter, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
