import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:event_tree/core/auth/neon_auth_session.dart';
import 'package:event_tree/core/auth/session_store.dart';
import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/features/auth/presentation/oauth_return_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api.dart';

const String _challenge =
    '__Secure-neon-auth.session_challenge=abc.def; Path=/; HttpOnly; Secure';

/// Answers the two Google calls the way the auth proxy does.
Dio _googleDio(List<RequestOptions> seen) => Dio()
  ..httpClientAdapter = FakeApiAdapter((options) {
    seen.add(options);
    if (options.path.endsWith('/sign-in/social')) {
      return ResponseBody.fromString(
        jsonEncode({'url': 'https://accounts.example/o', 'redirect': false}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
          'set-cookie': [_challenge],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'user': {'id': 'g-1', 'email': 'sam@example.com', 'name': 'Sam'},
        'session': {'id': 's-1'},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
        'x-auth-session': ['new-session'],
      },
    );
  });

void main() {
  test('Google sign-in keeps the challenge and trades the verifier', () async {
    final seen = <RequestOptions>[];
    final store = MemorySessionStore();
    final session = NeonAuthSession(
      origin: testOrigin,
      store: store,
      dio: _googleDio(seen),
    );

    final start = await session.startSocial(
      provider: 'google',
      callbackUrl: '$testOrigin/app-oauth.html',
    );
    expect(start.url, 'https://accounts.example/o');
    expect(start.challenge, '__Secure-neon-auth.session_challenge=abc.def');
    expect(seen.single.data, {
      'provider': 'google',
      'callbackURL': '$testOrigin/app-oauth.html',
      'disableRedirect': true,
    });

    final user = await session.finishSocial(
      verifier: 'v 1',
      challenge: start.challenge,
    );
    expect(user.email, 'sam@example.com');
    expect(seen.last.path, contains('neon_auth_session_verifier=v+1'));
    expect(seen.last.headers['cookie'], start.challenge);
    expect(await store.load(), 'new-session');
  });

  test('no challenge cookie means Google sign-in cannot start', () async {
    final session = NeonAuthSession(
      origin: testOrigin,
      store: MemorySessionStore(),
      dio: Dio()
        ..httpClientAdapter = FakeApiAdapter(
          (_) => ResponseBody.fromString(
            jsonEncode({'url': 'https://accounts.example/o'}),
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          ),
        ),
    );

    await expectLater(
      session.startSocial(provider: 'google', callbackUrl: 'x'),
      throwsA(isA<ApiError>()),
    );
  });

  testWidgets('coming back with no sign-in started says so', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      withFakeApi(
        fakeApiDio({}),
        child: const MaterialApp(home: OAuthReturnScreen(verifier: 'abc')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('expired'), findsOneWidget);
    expect(find.text('Back to log in'), findsOneWidget);
  });
}
