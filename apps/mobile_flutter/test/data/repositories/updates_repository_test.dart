import 'package:event_tree/data/models/app_update.dart';
import 'package:event_tree/data/repositories/updates_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppUpdate update(String id, DateTime at, {String link = '/gdg/devfest'}) =>
    AppUpdate(
      id: id,
      kind: UpdateKind.newEvent,
      title: 'New from @gdg',
      body: 'DevFest',
      link: link,
      at: at,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('keeps updates newest first and counts unread', () async {
    final repository = await UpdatesRepository.open();
    await repository.addAll([
      update('a', DateTime(2026, 11)),
      update('b', DateTime(2026, 11, 3)),
    ]);
    expect(repository.all().map((u) => u.id), ['b', 'a']);
    expect(repository.unreadCount(), 2);
  });

  test('adding the same update again keeps it read', () async {
    final repository = await UpdatesRepository.open();
    await repository.addAll([update('a', DateTime(2026, 11))]);
    await repository.markRead('a');
    await repository.addAll([update('a', DateTime(2026, 11))]);
    expect(repository.all(), hasLength(1));
    expect(repository.unreadCount(), 0);
  });

  test('marks by link, then all at once', () async {
    final repository = await UpdatesRepository.open();
    await repository.addAll([
      update('a', DateTime(2026, 11), link: '/x/1'),
      update('b', DateTime(2026, 11, 2), link: '/x/2'),
    ]);
    await repository.markLinkRead('/x/2');
    expect(repository.unreadCount(), 1);
    await repository.markAllRead();
    expect(repository.unreadCount(), 0);
  });

  test('skips a damaged entry instead of losing the inbox', () async {
    SharedPreferences.setMockInitialValues({
      'updates_v1':
          '[{"id":"ok","kind":"moved","title":"t","body":"b",'
          '"link":"/a/b","at":"2026-11-01T00:00:00Z"},{"kind":"nope"}]',
    });
    final repository = await UpdatesRepository.open();
    expect(repository.all().map((u) => u.id), ['ok']);
  });
}
