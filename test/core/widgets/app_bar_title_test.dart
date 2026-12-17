import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pomodoro/core/widgets/app_bar_title.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });
  setUp(rootBundle.clear);

  testWidgets('title ellipsizes instead of overflowing on a narrow screen', (
    tester,
  ) async {
    // A small phone with the largest accessibility text size, plus the two
    // actions the timer screen shows.
    tester.view.physicalSize = const Size(280 * 3, 600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        startLocale: const Locale('en'),
        saveLocale: false,
        child: Builder(
          builder: (context) => MaterialApp(
            localizationsDelegates: [
              ...context.localizationDelegates,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: context.supportedLocales,
            locale: context.locale,
            home: MediaQuery.withClampedTextScaling(
              minScaleFactor: 2,
              maxScaleFactor: 2,
              child: Scaffold(
                appBar: AppBar(
                  title: const AppBarTitle(),
                  actions: [
                    IconButton(onPressed: () {}, icon: const Icon(Icons.waves)),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.settings),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // Translations are read with real I/O, which fake test time never awaits.
    for (
      var i = 0;
      i < 100 && find.byType(AppBarTitle).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    expect(find.text('Nova Pomodoro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
