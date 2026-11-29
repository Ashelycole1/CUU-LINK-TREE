import 'package:dio/dio.dart';
import 'package:event_tree/core/theme/app_theme.dart';
import 'package:event_tree/data/models/profile.dart';
import 'package:event_tree/features/dashboard/presentation/widgets/page_details_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api.dart';

const ProfileDto profile = ProfileDto(
  username: 'gdg',
  displayName: 'GDG Kampala',
  bio: 'Developers who meet monthly.',
  socials: [
    SocialLinkDto(
      platform: SocialPlatform.instagram,
      url: 'https://instagram.com/gdg',
    ),
  ],
);

Future<List<RequestOptions>> pumpEditor(WidgetTester tester) async {
  final recorded = <RequestOptions>[];
  await tester.pumpWidget(
    withFakeApi(
      fakeApiDio({'/me/profile': profile.toJson()}, recorded: recorded),
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: PageDetailsEditor(profile: profile),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return recorded;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows the saved details, with nothing to save yet', (
    tester,
  ) async {
    await pumpEditor(tester);

    expect(find.text('GDG Kampala'), findsOneWidget);
    expect(find.text('Developers who meet monthly.'), findsOneWidget);
    expect(find.text('https://instagram.com/gdg'), findsOneWidget);
    expect(find.text('Add header image'), findsOneWidget);
    expect(find.text('All changes saved'), findsOneWidget);
  });

  testWidgets('saves the name, bio and social links together', (tester) async {
    final recorded = await pumpEditor(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Bio'),
      'Monthly meetups.',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'X'),
      'https://x.com/gdg',
    );
    await tester.pump();
    final save = find.text('Save details');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final patch = recorded.singleWhere((r) => r.method == 'PATCH');
    expect(patch.data, {
      'displayName': 'GDG Kampala',
      'bio': 'Monthly meetups.',
      'socials': [
        {'platform': 'instagram', 'url': 'https://instagram.com/gdg'},
        {'platform': 'x', 'url': 'https://x.com/gdg'},
      ],
    });
  });

  testWidgets('a page needs a name', (tester) async {
    final recorded = await pumpEditor(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Page name'), ' ');
    await tester.pump();
    final save = find.text('Save details');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();

    expect(find.text('Your page needs a name.'), findsOneWidget);
    expect(recorded.where((r) => r.method == 'PATCH'), isEmpty);
  });
}
