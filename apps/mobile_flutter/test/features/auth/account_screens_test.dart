import 'package:dio/dio.dart';
import 'package:event_tree/core/theme/app_theme.dart';
import 'package:event_tree/core/widgets/app_logo.dart';
import 'package:event_tree/features/auth/presentation/account_screen.dart';
import 'package:event_tree/features/auth/presentation/forgot_password_screen.dart';
import 'package:event_tree/features/auth/presentation/verify_email_screen.dart';
import 'package:event_tree/features/auth/presentation/welcome_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api.dart';

Future<void> pump(
  WidgetTester tester,
  Widget screen, {
  Map<String, Object?> routes = const {},
  List<RequestOptions>? recorded,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    withFakeApi(
      fakeApiDio(routes),
      authDio: fakeApiDio(routes, recorded: recorded),
      child: MaterialApp(theme: AppTheme.dark(), home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

FilledButton submit(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton).last);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('account screen', () {
    testWidgets('log in waits for a real-looking email and a password', (
      tester,
    ) async {
      await pump(tester, const AccountScreen());

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(submit(tester).onPressed, isNull);

      await tester.enterText(find.widgetWithText(TextField, 'Email'), 'nope');
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'secret',
      );
      await tester.pump();
      expect(submit(tester).onPressed, isNull);

      await tester.enterText(
        find.widgetWithText(TextField, 'Email'),
        'me@cavendish.ac.ug',
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Looks right'), findsOneWidget);
      expect(submit(tester).onPressed, isNotNull);
      expect(find.text('Forgot password?'), findsOneWidget);
    });

    testWidgets('the switch flips to a new account with password checks', (
      tester,
    ) async {
      await pump(tester, const AccountScreen());

      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      expect(find.text('Join Event Tree'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Your name'), findsOneWidget);
      expect(find.text('A number or symbol'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, 'Password'), 'abc');
      await tester.pumpAndSettle();
      expect(find.text('A letter'), findsOneWidget);
      expect(submit(tester).onPressed, isNull);
    });

    testWidgets('a host picks a handle and sees if it is free', (tester) async {
      await pump(
        tester,
        const AccountScreen(mode: AccountMode.join),
        routes: {
          '/auth/username/gdg': {
            'username': 'gdg',
            'available': true,
            'reason': '',
          },
        },
      );

      expect(find.widgetWithText(TextField, 'Handle'), findsNothing);
      await tester.tap(find.text('I host events'));
      await tester.pumpAndSettle();

      expect(find.text('Start your page'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Page name'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Handle'), 'gdg');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.textContaining("It's yours"), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Create my page'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Create my page'), findsOneWidget);
    });

    testWidgets('opening for a host starts with the page switch on', (
      tester,
    ) async {
      await pump(
        tester,
        const AccountScreen(mode: AccountMode.join, host: true),
      );

      expect(find.widgetWithText(TextField, 'Handle'), findsOneWidget);
    });
  });

  testWidgets('the code screen has six boxes and a resend countdown', (
    tester,
  ) async {
    await pump(tester, const VerifyEmailScreen(email: 'me@cavendish.ac.ug'));

    expect(find.text('Check your email'), findsOneWidget);
    expect(find.textContaining('me@cavendish.ac.ug'), findsOneWidget);
    String countdown() =>
        tester.widget<Text>(find.textContaining('Send a new code in')).data!;
    final before = countdown();
    await tester.pump(const Duration(seconds: 3));
    expect(countdown(), isNot(before));
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Send a new code'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '12a3');
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('welcome swipes through three cards and offers the way in', (
    tester,
  ) async {
    await pump(tester, const WelcomeScreen());

    expect(find.text('Every event near you'), findsOneWidget);
    expect(find.byType(AppLogo), findsWidgets);
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('I have an account'), findsOneWidget);
    expect(find.text('Just browse for now'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Never miss the start'), findsOneWidget);
    expect(find.bySemanticsLabel('Card 2 of 3'), findsOneWidget);
  });

  testWidgets('forgot password sends a code, then sets a new password', (
    tester,
  ) async {
    const auth = '$testOrigin/api/auth';
    final recorded = <RequestOptions>[];
    await pump(
      tester,
      const ForgotPasswordScreen(email: 'me@example.com'),
      recorded: recorded,
      routes: {
        '$auth/forget-password/email-otp': {'success': true},
      },
    );

    expect(find.text('Forgot your password?'), findsOneWidget);
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();

    final sent = recorded.singleWhere(
      (request) => request.path.endsWith('/forget-password/email-otp'),
    );
    expect(sent.data, {'email': 'me@example.com'});
    expect(find.text('Set a new password'), findsOneWidget);
    expect(find.textContaining('Send a new code in'), findsOneWidget);

    FilledButton button() =>
        tester.widget<FilledButton>(find.byType(FilledButton));
    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.enterText(
      find.widgetWithText(TextField, 'New password'),
      'short',
    );
    await tester.pump();
    expect(button().onPressed, isNull);

    await tester.enterText(
      find.widgetWithText(TextField, 'New password'),
      'longer-pass1',
    );
    await tester.pump();
    expect(button().onPressed, isNotNull);

    await tester.tap(find.text('Use a different email'));
    await tester.pumpAndSettle();
    expect(find.text('Forgot your password?'), findsOneWidget);
  });
}
