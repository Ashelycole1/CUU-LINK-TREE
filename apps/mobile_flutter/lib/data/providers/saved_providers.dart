import 'package:event_tree/core/analytics/analytics_events.dart';
import 'package:event_tree/core/analytics/posthog_analytics.dart';
import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/notifications/local_notification_service.dart';
import 'package:event_tree/data/models/event.dart';
import 'package:event_tree/data/models/saved_event.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:event_tree/data/repositories/library_repository.dart';
import 'package:event_tree/data/repositories/pages_repository.dart';
import 'package:event_tree/data/repositories/saved_repository.dart';
import 'package:event_tree/data/repositories/updates_repository.dart';
import 'package:event_tree/features/updates/application/engagement.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Thrown by Save and Follow when nobody is signed in.
///
/// Saved events and follows belong to an account, so screens catch this
/// and offer to log in (see `showSignInNeeded`).
class SignInRequired implements Exception {
  /// Creates the error.
  const new();

  @override
  String toString() => 'Log in to save events and follow hosts.';
}

/// The signed-in person's saved events and followed hosts.
///
/// This lives in `data/` rather than in the Saved feature because three
/// features need it: an event is saved from the event screen, a host is
/// followed from their page, and the Saved tab lists both.
@immutable
class SavedState {
  /// Creates a snapshot of the account's library.
  const new({
    this.events = const [],
    this.following = const [],
    this.signedIn = false,
  });

  /// Saved events, soonest first.
  final List<SavedEvent> events;

  /// The handles being followed.
  final List<String> following;

  /// Whether someone is signed in. Signed out, there is no library.
  final bool signedIn;

  /// The saved events still to come.
  List<SavedEvent> get upcoming =>
      events.where((event) => !event.isOver).toList();

  /// The saved events that have finished, most recent first.
  List<SavedEvent> get past =>
      events.where((event) => event.isOver).toList().reversed.toList();

  /// Whether [eventId] is saved.
  bool isSaved(String eventId) => events.any((event) => event.id == eventId);

  /// Whether [username] is followed.
  bool isFollowing(String username) => following.contains(username);

  /// Whether nothing has been saved or followed yet.
  bool get isEmpty => events.isEmpty && following.isEmpty;
}

/// Saving, following and the reminders that go with them.
///
/// The account on the server holds the list, so it is private to the
/// person and the same in the app and on the web. The phone keeps a
/// copy for reminders and background sync; signing out wipes it.
///
/// The notification permission is asked for here, the first time
/// someone saves or follows something, rather than on launch (plan
/// §5.3). Saving still works if they say no; they just get no reminder.
class SavedController extends AsyncNotifier<SavedState> {
  @override
  Future<SavedState> build() async {
    final repository = await ref.watch(savedRepositoryProvider.future);
    final auth = await ref.watch(authProvider.future);
    final ownerId = auth.identity?.id;
    final owner = repository.owner();
    if (ownerId == null) {
      if (owner != null) await _forgetAccount(repository);
      return const SavedState();
    }
    if (owner != null && owner != ownerId) await _forgetAccount(repository);
    try {
      await _adopt(repository, ownerId, await _fetch(repository, owner));
    } on ApiError {
      // Offline: the phone's copy of this account will do until later.
      if (repository.owner() != ownerId) rethrow;
    }
    return _read(repository);
  }

  /// The account's library. A copy on the phone with no owner was kept
  /// before accounts existed, so it moves into the account first.
  Future<Library> _fetch(SavedRepository repository, String? owner) {
    final library = ref.read(libraryRepositoryProvider);
    final saved = [for (final event in repository.savedEvents()) event.id];
    final following = repository.following();
    if (owner == null && (saved.isNotEmpty || following.isNotEmpty)) {
      return library.importLibrary(saved: saved, following: following);
    }
    return library.getLibrary();
  }

  /// Saves [event] if it is not saved, forgets it if it is, and
  /// schedules or cancels its reminders to match.
  ///
  /// Returns whether the event is saved afterwards, so the screen can
  /// say "Saved. We'll remind you" or "Removed". Throws
  /// [SignInRequired] when nobody is signed in.
  Future<bool> toggleSave(EventDto event, {required String username}) async {
    if (event.id.isEmpty) return false;
    final (repository, ownerId) = await _signedIn();
    final library = ref.read(libraryRepositoryProvider);
    if (repository.isSaved(event.id)) {
      await _adopt(repository, ownerId, await library.unsaveEvent(event.id));
      return false;
    }
    final allowed = await ref
        .read(notificationServiceProvider)
        .requestPermission();
    await _adopt(repository, ownerId, await library.saveEvent(event.id));
    final analytics = ref.read(analyticsProvider);
    await analytics.track(
      AnalyticsEvents.eventSaved,
      properties: {'event_status': event.status.wire},
    );
    if (allowed) {
      await analytics.track(
        AnalyticsEvents.reminderScheduled,
        properties: {'lead_hours': 24},
      );
    }
    return true;
  }

  /// Follows or unfollows [username]. Throws [SignInRequired] when
  /// nobody is signed in.
  ///
  /// Following records what the host has posted *now*, so the first
  /// background sync only announces what comes after this moment.
  Future<bool> toggleFollow(String username) async {
    if (username.isEmpty) return false;
    final (repository, ownerId) = await _signedIn();
    final library = ref.read(libraryRepositoryProvider);
    if (repository.isFollowing(username)) {
      await _adopt(repository, ownerId, await library.unfollowHost(username));
      return false;
    }
    await ref.read(notificationServiceProvider).requestPermission();
    await _adopt(repository, ownerId, await library.followHost(username));
    await _recordBaseline(repository, username);
    await ref.read(analyticsProvider).track(AnalyticsEvents.hostFollowed);
    return true;
  }

  /// Drops a saved event from the Saved tab.
  Future<void> forget(String eventId) async {
    final (repository, ownerId) = await _signedIn();
    final library = ref.read(libraryRepositoryProvider);
    await _adopt(repository, ownerId, await library.unsaveEvent(eventId));
  }

  Future<(SavedRepository, String)> _signedIn() async {
    final repository = await ref.read(savedRepositoryProvider.future);
    final ownerId = ref.read(authProvider).value?.identity?.id;
    if (ownerId == null) throw const SignInRequired();
    return (repository, ownerId);
  }

  /// Takes the account's copy, keeps reminders in step with it, and
  /// notes saved events the host has moved since the phone last looked.
  Future<void> _adopt(
    SavedRepository repository,
    String ownerId,
    Library library,
  ) async {
    final notifications = ref.read(notificationServiceProvider);
    final before = {
      if (repository.owner() == ownerId)
        for (final event in repository.savedEvents()) event.id: event,
    };
    final moved = <SavedEvent>[];
    for (final event in library.saved) {
      final old = before.remove(event.id);
      final same =
          old != null &&
          old.startsAt == event.startsAt &&
          old.endsAt == event.endsAt;
      if (same) continue;
      if (old != null && old.startsAt != event.startsAt) moved.add(event);
      if (!event.isOver) await notifications.scheduleReminders(event);
    }
    for (final gone in before.keys) {
      await notifications.cancelReminders(gone);
    }
    await repository.adopt(
      ownerId,
      events: library.saved,
      following: library.following,
    );
    if (moved.isNotEmpty) {
      final updates = await ref.read(updatesRepositoryProvider.future);
      final now = DateTime.now();
      await updates.addAll([
        for (final event in moved) movedUpdate(event, now),
      ]);
    }
    state = AsyncData(_read(repository));
  }

  /// Wipes the phone's copy of an account: on sign-out, or when someone
  /// else signs in on the same phone.
  Future<void> _forgetAccount(SavedRepository repository) async {
    final notifications = ref.read(notificationServiceProvider);
    for (final event in repository.savedEvents()) {
      await notifications.cancelReminders(event.id);
    }
    await repository.clear();
    await (await ref.read(updatesRepositoryProvider.future)).clear();
  }

  Future<void> _recordBaseline(
    SavedRepository repository,
    String username,
  ) async {
    try {
      final events = await ref
          .read(pagesRepositoryProvider)
          .listPageEvents(username, EventListQuery.upcoming);
      await repository.rememberSeen(username, {
        for (final event in events) event.id,
      });
    } on ApiError {
      // Offline: the first sync sets the baseline instead.
    }
  }

  static SavedState _read(SavedRepository repository) => SavedState(
    events: repository.savedEvents(),
    following: repository.following(),
    signedIn: repository.owner() != null,
  );
}

/// The account's saved events and follows, and the way to change them.
final savedProvider = AsyncNotifierProvider<SavedController, SavedState>(
  SavedController.new,
);

/// Whether one event is saved. False until the library has been read.
bool isEventSaved(AsyncValue<SavedState> saved, String eventId) =>
    saved.value?.isSaved(eventId) ?? false;

/// Whether one host is followed. False until the library has been read.
bool isHostFollowed(AsyncValue<SavedState> saved, String username) =>
    saved.value?.isFollowing(username) ?? false;
