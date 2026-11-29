import 'package:flutter/foundation.dart';

/// What an entry in the Updates inbox is about.
enum UpdateKind {
  /// A followed host posted an event.
  newEvent('new_event'),

  /// A saved event starts within a day.
  startsSoon('starts_soon'),

  /// A saved event's date or time changed.
  moved('moved'),

  /// A saved event has finished and is taking reviews.
  reviewsOpen('reviews_open');

  new(this.wire);

  /// How the kind is stored.
  final String wire;

  /// Reads a stored kind, or null for one this build does not know.
  static UpdateKind? fromWire(Object? value) {
    for (final kind in values) {
      if (kind.wire == value) return kind;
    }
    return null;
  }
}

/// One entry in the Updates inbox.
///
/// Updates live only on the phone, like saved events: nothing is sent
/// to the server, and an entry is just a reason to open an event.
@immutable
class AppUpdate {
  /// Creates an update.
  const new({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.link,
    required this.at,
    this.read = false,
  });

  /// Stable per cause, such as `new:<eventId>`, so the same news is
  /// never listed twice.
  final String id;

  /// What it is about.
  final UpdateKind kind;

  /// The headline, such as "New from @gdg".
  final String title;

  /// The event's title, or a short line about it.
  final String body;

  /// The app path it opens, `/:username/:slug`.
  final String link;

  /// When it happened, for sorting and "2h ago".
  final DateTime at;

  /// Whether it has been opened or cleared.
  final bool read;

  /// This update, marked read.
  AppUpdate markRead() => AppUpdate(
    id: id,
    kind: kind,
    title: title,
    body: body,
    link: link,
    at: at,
    read: true,
  );

  /// The stored form.
  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind.wire,
    'title': title,
    'body': body,
    'link': link,
    'at': at.toUtc().toIso8601String(),
    'read': read,
  };

  /// Reads a stored update, or null if it is damaged or from a newer
  /// build, so one bad entry never empties the inbox.
  static AppUpdate? tryParse(Object? json) {
    if (json is! Map) return null;
    final kind = UpdateKind.fromWire(json['kind']);
    final id = json['id'];
    final link = json['link'];
    final at = DateTime.tryParse('${json['at']}');
    if (kind == null || id is! String || link is! String || at == null) {
      return null;
    }
    return AppUpdate(
      id: id,
      kind: kind,
      title: '${json['title'] ?? ''}',
      body: '${json['body'] ?? ''}',
      link: link,
      at: at.toLocal(),
      read: json['read'] == true,
    );
  }
}
