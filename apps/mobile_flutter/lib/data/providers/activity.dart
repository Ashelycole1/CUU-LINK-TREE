/// "Your activity" on Profile: counts and milestones from things the
/// app really sees.
///
/// Nothing here claims someone attended an event, because the app cannot
/// know that. Reviews open only once an event has ended, so a review is
/// the closest honest signal; saves and follows are counted as what
/// they are.
library;

import 'package:event_tree/data/providers/saved_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What someone has done with the app on this phone.
@immutable
class ActivityCounts {
  /// Creates a set of counts.
  const new({
    this.saved = 0,
    this.following = 0,
    this.reviews = 0,
    this.photos = 0,
  });

  /// Events saved, past and upcoming.
  final int saved;

  /// Hosts followed.
  final int following;

  /// Reviews left from this phone.
  final int reviews;

  /// Photos added from this phone.
  final int photos;
}

/// One milestone and how close it is.
@immutable
class Milestone {
  /// Creates a milestone at [progress] out of [goal].
  const new({
    required this.id,
    required this.title,
    required this.hint,
    required this.progress,
    required this.goal,
  });

  /// Stable name, for icons and tests.
  final String id;

  /// What it is called.
  final String title;

  /// How to earn it.
  final String hint;

  /// How far along it is, capped at [goal].
  final int progress;

  /// What earns it.
  final int goal;

  /// Whether it has been earned.
  bool get earned => progress >= goal;
}

/// Every milestone, earned ones first, each in the order they are
/// usually reached.
List<Milestone> milestonesFor(ActivityCounts counts) {
  Milestone m(String id, String title, String hint, int value, int goal) =>
      Milestone(
        id: id,
        title: title,
        hint: hint,
        progress: value > goal ? goal : value,
        goal: goal,
      );
  final all = [
    m('first_save', 'First save', 'Save an event', counts.saved, 1),
    m('first_follow', 'First follow', 'Follow a host', counts.following, 1),
    m(
      'first_review',
      'First review',
      'Rate an event after it ends',
      counts.reviews,
      1,
    ),
    m('first_photo', 'Shutterbug', 'Add a photo to an event', counts.photos, 1),
    m('planner', 'Planner', 'Save 5 events', counts.saved, 5),
    m('insider', 'Insider', 'Follow 5 hosts', counts.following, 5),
    m('critic', 'Critic', 'Leave 5 reviews', counts.reviews, 5),
  ];
  return [...all.where((x) => x.earned), ...all.where((x) => !x.earned)];
}

/// Counts reviews and photos added from this phone.
///
/// Saves and follows are already on the phone (`savedProvider`); these
/// two happen on the server, so the app keeps its own tally.
class ActivityTally extends AsyncNotifier<({int reviews, int photos})> {
  static const String _reviewsKey = 'activity_reviews_v1';
  static const String _photosKey = 'activity_photos_v1';

  @override
  Future<({int reviews, int photos})> build() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      reviews: prefs.getInt(_reviewsKey) ?? 0,
      photos: prefs.getInt(_photosKey) ?? 0,
    );
  }

  /// Records one more review.
  Future<void> addReview() => _bump(_reviewsKey);

  /// Records one more photo.
  Future<void> addPhoto() => _bump(_photosKey);

  Future<void> _bump(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(key, (prefs.getInt(key) ?? 0) + 1);
      ref.invalidateSelf();
    } on Exception {
      // A missed count is not worth an error on screen.
    }
  }
}

/// Reviews and photos added from this phone.
final activityTallyProvider =
    AsyncNotifierProvider<ActivityTally, ({int reviews, int photos})>(
      ActivityTally.new,
    );

/// Everything "Your activity" shows.
final activityProvider = Provider<ActivityCounts>((ref) {
  final saved = ref.watch(savedProvider).value;
  final tally = ref.watch(activityTallyProvider).value;
  return ActivityCounts(
    saved: saved?.events.length ?? 0,
    following: saved?.following.length ?? 0,
    reviews: tally?.reviews ?? 0,
    photos: tally?.photos ?? 0,
  );
});
