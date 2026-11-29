import 'package:event_tree/data/models/app_update.dart';
import 'package:event_tree/data/models/community.dart';
import 'package:event_tree/data/models/event.dart';
import 'package:event_tree/data/models/saved_event.dart';
import 'package:event_tree/features/updates/application/engagement.dart';
import 'package:event_tree/features/updates/presentation/updates_screen.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 11, 29, 12);

SavedEvent saved(String id, Duration fromNow, {String user = 'gdg'}) {
  final start = now.add(fromNow);
  return SavedEvent(
    id: id,
    username: user,
    slug: id,
    title: 'Event $id',
    startsAt: start.toUtc().toIso8601String(),
    endsAt: start.add(const Duration(hours: 2)).toUtc().toIso8601String(),
  );
}

CommunityEventDto posted(String id, Duration fromNow, String host) {
  final start = now.add(fromNow);
  return CommunityEventDto(
    event: EventDto(
      id: id,
      slug: id,
      title: 'Event $id',
      startsAt: start.toUtc().toIso8601String(),
      endsAt: start.add(const Duration(hours: 2)).toUtc().toIso8601String(),
    ),
    host: CommunityHostDto(username: host),
  );
}

void main() {
  group('deriveSavedUpdates', () {
    test('flags events starting within a day', () {
      final updates = deriveSavedUpdates([
        saved('soon', const Duration(hours: 5)),
        saved('later', const Duration(days: 3)),
      ], now);
      expect(updates.map((u) => u.id), ['soon:soon']);
      expect(updates.single.kind, UpdateKind.startsSoon);
      expect(updates.single.link, '/gdg/soon');
    });

    test('asks for a review in the three days after an event', () {
      final updates = deriveSavedUpdates([
        saved('yesterday', const Duration(days: -1)),
        saved('old', const Duration(days: -10)),
      ], now);
      expect(updates.map((u) => u.id), ['reviews:yesterday']);
      expect(updates.single.kind, UpdateKind.reviewsOpen);
    });

    test('says nothing about a live event or a bad date', () {
      final updates = deriveSavedUpdates([
        saved('live', const Duration(hours: -1)),
        const SavedEvent(id: 'broken'),
      ], now);
      expect(updates, isEmpty);
    });
  });

  group('todayItems', () {
    test('puts live first, then soonest, and skips the far future', () {
      final items = todayItems(
        saved: [
          saved('friday', const Duration(days: 3)),
          saved('live', const Duration(minutes: -30)),
          saved('tomorrow', const Duration(days: 1)),
          saved('nextMonth', const Duration(days: 30)),
        ],
        following: const [],
        community: const [],
        now: now,
      );
      expect(items.map((i) => i.event.id), ['live', 'tomorrow', 'friday']);
      expect(items.first.reason, TodayReason.live);
    });

    test('adds events from followed hosts that are not saved yet', () {
      final items = todayItems(
        saved: [saved('mine', const Duration(days: 2))],
        following: const ['chess'],
        community: [
          posted('mine', const Duration(days: 2), 'gdg'),
          posted('match', const Duration(days: 1), 'chess'),
          posted('other', const Duration(days: 1), 'drama'),
        ],
        now: now,
      );
      expect(items.map((i) => i.event.id), ['match', 'mine']);
      expect(items.first.reason, TodayReason.followed);
      expect(items.first.event.username, 'chess');
    });

    test('shows at most todayLimit cards', () {
      final items = todayItems(
        saved: [
          for (var i = 0; i < 15; i++) saved('e$i', Duration(hours: i + 1)),
        ],
        following: const [],
        community: const [],
        now: now,
      );
      expect(items, hasLength(todayLimit));
    });
  });

  test('timeAgo reads naturally', () {
    expect(timeAgo(now, now), 'just now');
    expect(timeAgo(now.subtract(const Duration(minutes: 5)), now), '5m ago');
    expect(timeAgo(now.subtract(const Duration(hours: 3)), now), '3h ago');
    expect(timeAgo(now.subtract(const Duration(days: 2)), now), '2d ago');
    expect(timeAgo(now.subtract(const Duration(days: 15)), now), '2w ago');
    expect(timeAgo(now.add(const Duration(hours: 4)), now), 'in 4h');
  });
}
