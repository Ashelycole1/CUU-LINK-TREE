import 'package:event_tree/data/models/app_update.dart';
import 'package:event_tree/data/providers/saved_providers.dart';
import 'package:event_tree/data/repositories/updates_repository.dart';
import 'package:event_tree/features/discover/application/discover_providers.dart';
import 'package:event_tree/features/updates/application/engagement.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The phone's Updates store, opened once.
final updatesRepositoryProvider = FutureProvider<UpdatesRepository>(
  (ref) => UpdatesRepository.open(),
);

/// The Updates inbox, newest first.
///
/// Each read picks up what the background sync wrote and adds the
/// updates that follow from saved events ("starting soon", "how was
/// it?"), so the inbox is current whenever it is looked at.
class UpdatesController extends AsyncNotifier<List<AppUpdate>> {
  @override
  Future<List<AppUpdate>> build() async {
    final saved = ref.watch(savedProvider).value?.events ?? const [];
    final repository = await ref.watch(updatesRepositoryProvider.future);
    await repository.reload();
    await repository.addAll(deriveSavedUpdates(saved, DateTime.now()));
    return repository.all();
  }

  /// Re-reads the store, for when the app comes back to the front.
  Future<void> refresh() async => ref.invalidateSelf();

  /// Marks one update read.
  Future<void> markRead(String id) =>
      _change((repository) => repository.markRead(id));

  /// Marks every update that opens [link] read.
  Future<void> markLinkRead(String link) =>
      _change((repository) => repository.markLinkRead(link));

  /// Marks everything read.
  Future<void> markAllRead() =>
      _change((repository) => repository.markAllRead());

  Future<void> _change(
    Future<void> Function(UpdatesRepository repository) action,
  ) async {
    final repository = await ref.read(updatesRepositoryProvider.future);
    await action(repository);
    state = AsyncData(repository.all());
  }
}

/// The Updates inbox, and the way to mark it read.
final updatesProvider =
    AsyncNotifierProvider<UpdatesController, List<AppUpdate>>(
      UpdatesController.new,
    );

/// How many updates are unread, for the bell's badge.
final unreadUpdatesProvider = Provider<int>(
  (ref) =>
      ref
          .watch(updatesProvider)
          .value
          ?.where((update) => !update.read)
          .length ??
      0,
);

/// The Today strip: saved events that are live or coming up, then
/// upcoming events from followed hosts.
final todayProvider = Provider<List<TodayItem>>((ref) {
  final saved = ref.watch(savedProvider).value ?? const SavedState();
  final community = ref.watch(communityProvider).value?.events ?? const [];
  return todayItems(
    saved: saved.events,
    following: saved.following,
    community: community,
    now: DateTime.now(),
  );
});
