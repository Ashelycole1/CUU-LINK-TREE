import 'dart:async';

import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/async_view.dart';
import 'package:event_tree/core/widgets/sign_in_prompt.dart';
import 'package:event_tree/data/models/app_update.dart';
import 'package:event_tree/data/providers/saved_providers.dart';
import 'package:event_tree/features/updates/application/updates_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The Updates inbox at `/app/updates`, opened from the bell on Discover.
///
/// New events from followed hosts, saved events about to start or whose
/// time changed, and finished events asking for a review. Everything
/// here was worked out on the phone; nothing is sent anywhere.
class UpdatesScreen extends ConsumerWidget {
  /// Creates the inbox.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updates = ref.watch(updatesProvider);
    final unread = ref.watch(unreadUpdatesProvider);
    final signedIn = ref.watch(savedProvider).value?.signedIn ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Updates'),
        actions: [
          if (signedIn && unread > 0)
            TextButton(
              onPressed: () =>
                  unawaited(ref.read(updatesProvider.notifier).markAllRead()),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: !signedIn
          ? const SignInPrompt(what: 'your updates', from: AppRoutes.updates)
          : AsyncView<List<AppUpdate>>(
              value: updates,
              onRetry: () => ref.invalidate(updatesProvider),
              data: (list) => list.isEmpty
                  ? const _NothingYet()
                  : RefreshIndicator(
                      onRefresh: () =>
                          ref.read(updatesProvider.notifier).refresh(),
                      child: _UpdateList(updates: list),
                    ),
            ),
    );
  }
}

class _UpdateList extends ConsumerWidget {
  const new({required this.updates});

  final List<AppUpdate> updates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fresh = updates.where((update) => !update.read).toList();
    final earlier = updates.where((update) => update.read).toList();
    void open(AppUpdate update) {
      unawaited(ref.read(updatesProvider.notifier).markRead(update.id));
      unawaited(context.push(update.link));
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        if (fresh.isNotEmpty) ...[
          const _Heading('New'),
          for (final update in fresh)
            _UpdateTile(update: update, onTap: () => open(update)),
        ],
        if (earlier.isNotEmpty) ...[
          const _Heading('Earlier'),
          for (final update in earlier)
            _UpdateTile(update: update, onTap: () => open(update)),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.xl,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppType.label.copyWith(color: context.colors.textSubtle),
      ),
    ),
  );
}

/// One update: an icon for its kind, what happened, and how long ago.
class _UpdateTile extends StatelessWidget {
  const new({required this.update, required this.onTap});

  final AppUpdate update;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (icon, tint) = _look(update.kind, colors);
    return Semantics(
      button: true,
      label:
          '${update.read ? '' : 'Unread. '}${update.title}. ${update.body}. '
          '${timeAgo(update.at, DateTime.now())}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: tint),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      update.title,
                      style: AppType.title.copyWith(
                        fontWeight: update.read
                            ? FontWeight.w500
                            : FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      update.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body.copyWith(color: colors.textMuted),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      timeAgo(update.at, DateTime.now()),
                      style: AppType.caption.copyWith(color: colors.textSubtle),
                    ),
                  ],
                ),
              ),
              if (!update.read)
                Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.sm,
                    top: AppSpacing.sm,
                  ),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static (IconData, Color) _look(UpdateKind kind, AppPalette colors) =>
      switch (kind) {
        UpdateKind.newEvent => (LucideIcons.sparkles, colors.accentInk),
        UpdateKind.startsSoon => (LucideIcons.alarmClock, colors.success),
        UpdateKind.moved => (LucideIcons.calendarClock, colors.danger),
        UpdateKind.reviewsOpen => (LucideIcons.star, colors.accentInk),
      };
}

/// "just now", "5m ago", "3h ago", "2d ago", or "in 4h" for a moment
/// still ahead (a "starting soon" entry can be dated a little early).
String timeAgo(DateTime at, DateTime now) {
  final gap = now.difference(at);
  if (gap.isNegative) {
    final ahead = gap.abs();
    return ahead.inHours >= 1 ? 'in ${ahead.inHours}h' : 'soon';
  }
  if (gap.inMinutes < 1) return 'just now';
  if (gap.inHours < 1) return '${gap.inMinutes}m ago';
  if (gap.inDays < 1) return '${gap.inHours}h ago';
  if (gap.inDays < 7) return '${gap.inDays}d ago';
  return '${(gap.inDays / 7).floor()}w ago';
}

class _NothingYet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: LucideIcons.bellRing,
    heading: 'Nothing new yet',
    message:
        'Follow a few hosts and save the events you like. New events, '
        'reminders and "how was it?" requests will land here.',
    action: FilledButton(
      onPressed: () => context.go(AppRoutes.discover),
      child: const Text('Find hosts'),
    ),
  );
}
