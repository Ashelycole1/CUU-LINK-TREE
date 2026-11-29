import 'dart:convert';

import 'package:event_tree/data/models/app_update.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Updates inbox, kept on the phone.
///
/// The background sync writes here from its own isolate, so every read
/// in the app first calls [reload]: `SharedPreferences` caches values
/// per isolate and would otherwise miss what the background wrote.
class UpdatesRepository {
  /// Reads and writes through [_prefs].
  const new(this._prefs);

  /// Opens the store.
  static Future<UpdatesRepository> open() async =>
      UpdatesRepository(await SharedPreferences.getInstance());

  /// How many updates are kept; older ones fall off the end.
  static const int limit = 60;

  static const String _key = 'updates_v1';

  final SharedPreferences _prefs;

  /// Picks up anything another isolate wrote since the last read.
  Future<void> reload() => _prefs.reload();

  /// Every update, newest first.
  List<AppUpdate> all() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.map(AppUpdate.tryParse).whereType<AppUpdate>().toList()
        ..sort((a, b) => b.at.compareTo(a.at));
    } on FormatException {
      return const [];
    }
  }

  /// How many have not been opened.
  int unreadCount() => all().where((update) => !update.read).length;

  /// Adds every update in [updates] whose id is not already there.
  ///
  /// An id that is already stored keeps its read state, so a derived
  /// update ("starts soon") does not come back unread on every launch.
  /// Returns how many were new.
  Future<int> addAll(Iterable<AppUpdate> updates) async {
    final current = all();
    final known = {for (final update in current) update.id};
    final fresh = [
      for (final update in updates)
        if (known.add(update.id)) update,
    ];
    if (fresh.isEmpty) return 0;
    await _write([...fresh, ...current]);
    return fresh.length;
  }

  /// Marks one update read.
  Future<void> markRead(String id) =>
      _update((update) => update.id == id ? update.markRead() : update);

  /// Marks every update that opens [link] read, for a notification tap.
  Future<void> markLinkRead(String link) =>
      _update((update) => update.link == link ? update.markRead() : update);

  /// Empties the inbox, at sign-out.
  Future<void> clear() => _prefs.remove(_key);

  /// Marks everything read.
  Future<void> markAllRead() => _update((update) => update.markRead());

  Future<void> _update(AppUpdate Function(AppUpdate) change) =>
      _write(all().map(change).toList());

  Future<void> _write(List<AppUpdate> updates) {
    updates.sort((a, b) => b.at.compareTo(a.at));
    final kept = updates.take(limit).map((update) => update.toJson());
    return _prefs.setString(_key, jsonEncode(kept.toList()));
  }
}

/// The phone's Updates store, opened once.
final updatesRepositoryProvider = FutureProvider<UpdatesRepository>(
  (ref) => UpdatesRepository.open(),
);
