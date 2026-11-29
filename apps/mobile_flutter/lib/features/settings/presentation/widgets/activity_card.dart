import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/data/providers/activity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// "Your activity": four counts and the milestones they earn.
///
/// Earned milestones are filled in the accent; the rest show how far
/// along they are, so there is always a next one in reach.
class ActivityCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final counts = ref.watch(activityProvider);
    final milestones = milestonesFor(counts);
    final earned = milestones.where((m) => m.earned).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Your activity', style: AppType.title),
                ),
                Text(
                  '$earned of ${milestones.length} milestones',
                  style: AppType.caption.copyWith(color: colors.textSubtle),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                _Stat(value: counts.saved, label: 'Saved'),
                _Stat(value: counts.following, label: 'Following'),
                _Stat(value: counts.reviews, label: 'Reviews'),
                _Stat(value: counts.photos, label: 'Photos'),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final milestone in milestones)
                  _MilestoneChip(milestone: milestone),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const new({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: AppType.heading),
          Text(
            label,
            style: AppType.caption.copyWith(color: context.colors.textMuted),
          ),
        ],
      ),
    ),
  );
}

/// One milestone: filled when earned, otherwise "2/5" and how to get it.
class _MilestoneChip extends StatelessWidget {
  const new({required this.milestone});

  final Milestone milestone;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final earned = milestone.earned;
    final foreground = earned ? colors.onAccent : colors.textMuted;
    return Tooltip(
      message: earned ? 'Earned' : milestone.hint,
      child: Semantics(
        label: earned
            ? '${milestone.title}, earned'
            : '${milestone.title}, ${milestone.progress} of '
                  '${milestone.goal}. ${milestone.hint}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: earned ? colors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: earned ? null : Border.all(color: colors.borderStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_iconFor(milestone.id), size: 14, color: foreground),
              const SizedBox(width: AppSpacing.xs),
              Text(
                earned
                    ? milestone.title
                    : '${milestone.title} '
                          '${milestone.progress}/${milestone.goal}',
                style: AppType.caption.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _iconFor(String id) => switch (id) {
    'first_save' || 'planner' => LucideIcons.bookmark,
    'first_follow' || 'insider' => LucideIcons.userPlus,
    'first_review' || 'critic' => LucideIcons.star,
    'first_photo' => LucideIcons.camera,
    _ => LucideIcons.award,
  };
}
