/// The rules behind the Updates inbox and the Today strip.
///
/// Pure functions of what the phone already knows, with `now` passed in,
/// so every rule can be tested at a fixed moment.
library;

import 'package:event_tree/core/util/format.dart';
import 'package:event_tree/data/models/app_update.dart';
import 'package:event_tree/data/models/community.dart';
import 'package:event_tree/data/models/saved_event.dart';
import 'package:flutter/foundation.dart';

/// How far ahead a saved event counts as "starting soon".
const Duration startsSoonWindow = Duration(hours: 24);

/// How long after a saved event ends it still asks for a review.
const Duration reviewsOpenWindow = Duration(days: 3);

/// How far ahead the Today strip looks.
const Duration todayHorizon = Duration(days: 7);

/// The most cards the Today strip shows.
const int todayLimit = 10;

/// The app path of an event.
String eventLink(String username, String slug) => '/$username/$slug';

/// Updates the phone can work out by itself from saved events: those
/// starting within a day, and those that just ended and want a review.
///
/// Ids are stable per event and reason, so asking again later adds
/// nothing new (see `UpdatesRepository.addAll`).
List<AppUpdate> deriveSavedUpdates(List<SavedEvent> saved, DateTime now) {
  final updates = <AppUpdate>[];
  for (final event in saved) {
    final start = event.startsAtLocal;
    if (start == null) continue;
    final end = event.endsAtLocal ?? start;
    final link = eventLink(event.username, event.slug);
    if (start.isAfter(now) && !start.isAfter(now.add(startsSoonWindow))) {
      updates.add(
        AppUpdate(
          id: 'soon:${event.id}',
          kind: UpdateKind.startsSoon,
          title: 'Starting soon',
          body: '${event.title} · ${Format.time(start)}',
          link: link,
          at: start.subtract(startsSoonWindow),
        ),
      );
    }
    if (!end.isAfter(now) && end.isAfter(now.subtract(reviewsOpenWindow))) {
      updates.add(
        AppUpdate(
          id: 'reviews:${event.id}',
          kind: UpdateKind.reviewsOpen,
          title: 'How was it?',
          body: 'Rate ${event.title} and add your photos',
          link: link,
          at: end,
        ),
      );
    }
  }
  return updates;
}

/// A followed host posted the event [eventId], called [title].
AppUpdate newEventUpdate(
  String username,
  String eventId,
  String slug,
  String title,
  DateTime now,
) => AppUpdate(
  id: 'new:$eventId',
  kind: UpdateKind.newEvent,
  title: 'New from @$username',
  body: title,
  link: eventLink(username, slug),
  at: now,
);

/// A saved [event] moved; its start is the new one.
AppUpdate movedUpdate(SavedEvent event, DateTime now) {
  final start = event.startsAtLocal;
  final when = start == null
      ? 'New time'
      : 'Now ${Format.shortDate(start)} · ${Format.time(start)}';
  return AppUpdate(
    id: 'moved:${event.id}:${event.startsAt}',
    kind: UpdateKind.moved,
    title: 'Time changed',
    body: '${event.title} · $when',
    link: eventLink(event.username, event.slug),
    at: now,
  );
}

/// Why an event is in the Today strip.
enum TodayReason {
  /// Happening right now.
  live,

  /// Saved, and coming up within [todayHorizon].
  saved,

  /// From a followed host, not saved yet.
  followed,
}

/// One card in the Today strip.
@immutable
class TodayItem {
  /// Creates a card for [event].
  const new({required this.event, required this.reason});

  /// The event, in its saved form so saved and unsaved look the same.
  final SavedEvent event;

  /// Why it is here.
  final TodayReason reason;
}

/// What the Today strip shows: saved events that are live or coming up,
/// then upcoming events from followed hosts that are not saved yet.
///
/// Live events come first, then the rest soonest first.
List<TodayItem> todayItems({
  required List<SavedEvent> saved,
  required List<String> following,
  required List<CommunityEventDto> community,
  required DateTime now,
}) {
  final horizon = now.add(todayHorizon);
  bool isLive(SavedEvent event) {
    final start = event.startsAtLocal;
    if (start == null) return false;
    final end = event.endsAtLocal ?? start;
    return !start.isAfter(now) && end.isAfter(now);
  }

  bool isAhead(SavedEvent event) {
    final start = event.startsAtLocal;
    return start != null && start.isAfter(now) && !start.isAfter(horizon);
  }

  final items = <TodayItem>[];
  final savedIds = {for (final event in saved) event.id};
  for (final event in saved) {
    if (isLive(event)) {
      items.add(TodayItem(event: event, reason: TodayReason.live));
    } else if (isAhead(event)) {
      items.add(TodayItem(event: event, reason: TodayReason.saved));
    }
  }
  final followed = following.toSet();
  for (final entry in community) {
    if (!followed.contains(entry.host.username)) continue;
    if (savedIds.contains(entry.event.id)) continue;
    final event = entry.event.toSaved(entry.host.username);
    if (isLive(event)) {
      items.add(TodayItem(event: event, reason: TodayReason.live));
    } else if (isAhead(event)) {
      items.add(TodayItem(event: event, reason: TodayReason.followed));
    }
  }
  items.sort((a, b) {
    final live =
        (a.reason == TodayReason.live ? 0 : 1) -
        (b.reason == TodayReason.live ? 0 : 1);
    if (live != 0) return live;
    final far = DateTime.utc(9999);
    return (a.event.startsAtLocal ?? far).compareTo(
      b.event.startsAtLocal ?? far,
    );
  });
  return items.take(todayLimit).toList();
}
