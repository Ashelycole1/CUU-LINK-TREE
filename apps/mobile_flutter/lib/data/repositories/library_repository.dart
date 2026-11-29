import 'package:dio/dio.dart';
import 'package:event_tree/core/network/dio_provider.dart';
import 'package:event_tree/data/models/saved_event.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A signed-in person's saved events and followed hosts, as the server
/// keeps them.
typedef Library = ({List<SavedEvent> saved, List<String> following});

/// The account's library at `/library`: private to whoever is signed in.
///
/// One method per endpoint in `EventTreeClient.ts`, with the same names.
/// Every call needs a sign-in (not a page); the server only ever answers
/// with the caller's own library, filled in from the live events.
class LibraryRepository {
  /// Talks through [_dio], which signs each request with the session.
  const new(this._dio);

  final Dio _dio;

  /// Everything saved and followed on this account.
  Future<Library> getLibrary() => _call('GET', '/library');

  /// Saves the event with [eventId].
  Future<Library> saveEvent(String eventId) =>
      _call('PUT', '/library/saved/${_seg(eventId)}');

  /// Forgets the event with [eventId].
  Future<Library> unsaveEvent(String eventId) =>
      _call('DELETE', '/library/saved/${_seg(eventId)}');

  /// Follows [username].
  Future<Library> followHost(String username) =>
      _call('PUT', '/library/following/${_seg(username)}');

  /// Stops following [username].
  Future<Library> unfollowHost(String username) =>
      _call('DELETE', '/library/following/${_seg(username)}');

  /// Moves what this phone kept before signing in into the account.
  Future<Library> importLibrary({
    required List<String> saved,
    required List<String> following,
  }) => _call(
    'POST',
    '/library/import',
    data: {'saved': saved, 'following': following},
  );

  Future<Library> _call(String method, String path, {Object? data}) =>
      apiCall(() async {
        final response = await _dio.request<dynamic>(
          path,
          data: data ?? (method == 'GET' ? null : const <String, dynamic>{}),
          options: Options(method: method),
        );
        return parseLibrary(response.data);
      });

  static String _seg(String value) => Uri.encodeComponent(value);
}

/// Reads a `LibraryDTO`, skipping anything malformed rather than failing.
Library parseLibrary(Object? data) {
  final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};
  final saved = map['saved'];
  final following = map['following'];
  return (
    saved: [
      if (saved is List)
        for (final item in saved)
          if (item is Map<String, dynamic>) SavedEvent.fromJson(item),
    ].where((event) => event.id.isNotEmpty).toList(),
    following: [
      if (following is List)
        for (final item in following)
          if (item is String && item.isNotEmpty) item,
    ],
  );
}

/// The account's library on the server.
final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(ref.watch(dioProvider)),
);
