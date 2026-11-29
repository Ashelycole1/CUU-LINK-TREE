import 'package:event_tree/data/providers/activity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nothing is earned on a new phone', () {
    final milestones = milestonesFor(const ActivityCounts());
    expect(milestones.where((m) => m.earned), isEmpty);
  });

  test('earned ones come first and progress stops at the goal', () {
    final milestones = milestonesFor(
      const ActivityCounts(saved: 7, following: 2, reviews: 1),
    );
    final earned = milestones.where((m) => m.earned).map((m) => m.id).toList();
    expect(earned, ['first_save', 'first_follow', 'first_review', 'planner']);
    expect(milestones.take(earned.length).every((m) => m.earned), isTrue);
    expect(milestones.firstWhere((m) => m.id == 'planner').progress, 5);
    final insider = milestones.firstWhere((m) => m.id == 'insider');
    expect((insider.progress, insider.earned), (2, false));
  });
}
