import 'dart:async';

import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/category_icon.dart';
import 'package:event_tree/core/widgets/countdown.dart';
import 'package:event_tree/core/widgets/safe_network_image.dart';
import 'package:event_tree/data/models/saved_event.dart';
import 'package:event_tree/features/updates/application/engagement.dart';
import 'package:event_tree/features/updates/application/updates_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// "For you": the top of Discover.
///
/// Saved events that are live or coming up this week, each with a
/// ticking countdown, then what the hosts you follow have coming up.
/// With nothing saved or followed yet, one card says how to fill it.
class TodayStrip extends ConsumerWidget {
  /// Creates the strip. [hasAnything] is whether anything is saved or
  /// followed at all, which decides between the hint and nothing.
  const new({required this.hasAnything, super.key});

  /// Whether anything is saved or followed.
  final bool hasAnything;

  static const double _height = 168;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(todayProvider);
    if (items.isEmpty) {
      return hasAnything ? const SizedBox.shrink() : const _StartHere();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Semantics(
            header: true,
            child: const Text('For you', style: AppType.heading),
          ),
        ),
        SizedBox(
          height: _height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            itemCount: items.length,
            separatorBuilder: (context, _) =>
                const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) => _TodayCard(item: items[index]),
          ),
        ),
      ],
    );
  }
}

/// One event: its poster, why it is here, its title and a countdown.
class _TodayCard extends StatelessWidget {
  const new({required this.item});

  final TodayItem item;

  static const double _width = 248;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final event = item.event;
    final start = event.startsAtLocal;
    final end = event.endsAtLocal ?? start;
    final hasCover = event.coverUrl.isNotEmpty;
    // Over a poster the text sits on a dark scrim, so it is white in
    // both themes; without one it uses the theme's own text colour.
    final ink = hasCover ? Colors.white : colors.text;
    final soft = hasCover ? Colors.white70 : colors.textMuted;
    return Semantics(
      button: true,
      label: '${_reasonLabel(item)}. ${event.title}',
      child: Material(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => unawaited(
            context.push(AppRoutes.event(event.username, event.slug)),
          ),
          child: SizedBox(
            width: _width,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasCover) ...[
                  SafeNetworkImage(url: event.coverUrl),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x33000000), Color(0xD9000000)],
                      ),
                    ),
                  ),
                ] else
                  Align(
                    alignment: const Alignment(0.85, -0.6),
                    child: Icon(
                      iconForCategory(event.category),
                      size: 56,
                      color: colors.textSubtle.withValues(alpha: 0.35),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ReasonChip(item: item),
                      const Spacer(),
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.title.copyWith(color: ink),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (start != null && end != null)
                        Countdown(
                          startsAt: start,
                          endsAt: end,
                          style: AppType.caption.copyWith(color: soft),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _reasonLabel(TodayItem item) => switch (item.reason) {
  TodayReason.live => 'Live now',
  TodayReason.saved => 'Saved',
  TodayReason.followed => 'From @${item.event.username}',
};

/// "Live now" with a pulsing dot, "Saved", or "From @host".
class _ReasonChip extends StatelessWidget {
  const new({required this.item});

  final TodayItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final live = item.reason == TodayReason.live;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: live ? colors.accent : colors.background.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (live)
            _PulsingDot(color: colors.onAccent)
          else
            Icon(
              item.reason == TodayReason.saved
                  ? LucideIcons.bookmark
                  : LucideIcons.userCheck,
              size: 13,
              color: colors.text,
            ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            _reasonLabel(item),
            style: AppType.caption.copyWith(
              color: live ? colors.onAccent : colors.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// A dot that breathes, so "Live now" reads as live. Still when the
/// phone asks for less motion.
class _PulsingDot extends StatefulWidget {
  const new({required this.color});

  final Color color;

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween<double>(begin: 0.35, end: 1).animate(_controller),
    child: Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
    ),
  );
}

/// What the strip says before anything is saved or followed.
class _StartHere extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
              ),
              child: Icon(LucideIcons.sparkles, color: colors.onAccent),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Make this yours', style: AppType.title),
                  const SizedBox(height: 2),
                  Text(
                    'Save an event or follow a host. Countdowns, live '
                    'events and new posts from your hosts show up here.',
                    style: AppType.body.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
