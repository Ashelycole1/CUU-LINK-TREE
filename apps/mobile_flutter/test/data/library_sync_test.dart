import 'package:dio/dio.dart';
import 'package:event_tree/core/auth/session_store.dart';
import 'package:event_tree/core/network/dio_provider.dart';
import 'package:event_tree/core/notifications/local_notification_service.dart';
import 'package:event_tree/data/models/saved_event.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:event_tree/data/providers/saved_providers.dart';
import 'package:event_tree/data/repositories/saved_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

const SavedEvent devfest = SavedEvent(
  id: 'evt_1',
  username: 'gdg',
  slug: 'devfest',
  title: 'DevFest Kampala',
  startsAt: '2099-12-05T17:00:00.000Z',
  endsAt: '2099-12-05T21:00:00.000Z',
);

ProviderContainer containerFor(
  Map<String, Object?> routes, {
  bool signedIn = true,
  List<RequestOptions>? recorded,
  FakeNotifications? notifications,
}) {
  final container = ProviderContainer(
    overrides: [
      dioProvider.overrideWithValue(fakeApiDio(routes, recorded: recorded)),
      sessionStoreProvider.overrideWithValue(MemorySessionStore()),
      notificationServiceProvider.overrideWithValue(
        notifications ?? FakeNotifications(),
      ),
      if (signedIn) authProvider.overrideWith(() => FakeAuth(testVisitor)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('what the phone saved before accounts moves in at sign-in', () async {
    final local = await SavedRepository.open();
    await local.save(devfest);
    await local.follow('gdg');
    final recorded = <RequestOptions>[];

    final container = containerFor({
      '/library/import': libraryJson(saved: [devfest], following: ['gdg']),
    }, recorded: recorded);
    final state = await container.read(savedProvider.future);

    expect(recorded.single.path, '/library/import');
    expect(recorded.single.data, {
      'saved': ['evt_1'],
      'following': ['gdg'],
    });
    expect(state.signedIn, isTrue);
    expect(state.isSaved('evt_1'), isTrue);
    expect(local.owner(), testVisitor.id);
  });

  test('signed out, nothing shows and the account copy is wiped', () async {
    final local = await SavedRepository.open();
    await local.adopt('someone', events: [devfest], following: ['gdg']);
    final notifications = FakeNotifications();

    final container = containerFor(
      const {},
      signedIn: false,
      notifications: notifications,
    );
    final state = await container.read(savedProvider.future);

    expect(state.signedIn, isFalse);
    expect(state.isEmpty, isTrue);
    expect(local.savedEvents(), isEmpty);
    expect(local.following(), isEmpty);
    expect(local.owner(), isNull);
    expect(notifications.cancelled, ['evt_1']);
  });

  test('saving while signed out asks for a sign-in', () async {
    final container = containerFor(const {}, signedIn: false);
    await container.read(savedProvider.future);

    await expectLater(
      container.read(savedProvider.notifier).toggleFollow('gdg'),
      throwsA(isA<SignInRequired>()),
    );
  });

  test('a saved event the host moved shows up as moved', () async {
    final local = await SavedRepository.open();
    await local.adopt(testVisitor.id, events: [devfest], following: const []);
    final moved = devfest.copyWith(startsAt: '2099-12-06T17:00:00.000Z');
    final notifications = FakeNotifications();

    final container = containerFor({
      '/library': libraryJson(saved: [moved]),
    }, notifications: notifications);
    final state = await container.read(savedProvider.future);

    expect(state.events.single.startsAt, moved.startsAt);
    expect(notifications.scheduled.single.startsAt, moved.startsAt);
  });
}
