import 'package:event_tree/app.dart';
import 'package:event_tree/features/discover/presentation/discover_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the app starts on Discover with four tabs', (tester) async {
    await tester.pumpWidget(
      withFakeApi(
        fakeApiDio({'/community': communityJson()}),
        child: const EventTreeApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DiscoverScreen), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    for (final label in ['Discover', 'Saved', 'Host', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('the app follows the phone into dark mode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      withFakeApi(
        fakeApiDio({'/community': communityJson()}),
        child: const EventTreeApp(),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(DiscoverScreen));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Theme.of(context).scaffoldBackgroundColor, const Color(0xFF121212));
  });

  testWidgets('and into light mode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      withFakeApi(
        fakeApiDio({'/community': communityJson()}),
        child: const EventTreeApp(),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(DiscoverScreen));
    expect(Theme.of(context).brightness, Brightness.light);
    expect(Theme.of(context).scaffoldBackgroundColor, const Color(0xFFFBFBFA));
  });
}
