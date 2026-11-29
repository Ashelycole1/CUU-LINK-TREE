import 'package:event_tree/core/theme/page_theme.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/safe_network_image.dart';
import 'package:event_tree/data/models/community.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The row of hosts under the Discover feed.
///
/// Every registered page appears here, those with upcoming events
/// first, which is the order the server returns them in. It is how a
/// student finds a club they have not heard of yet, and follows it
/// without leaving Discover.
class HostRail extends StatelessWidget {
  /// Shows [pages] as circular avatars, opening one through [onOpen] and
  /// following or unfollowing through [onToggleFollow].
  const new({
    required this.pages,
    required this.following,
    required this.onOpen,
    required this.onToggleFollow,
    super.key,
  });

  /// Every registered page, in the server's order.
  final List<CommunityPageDto> pages;

  /// The handles this phone follows.
  final Set<String> following;

  /// Called with the username of the host tapped.
  final ValueChanged<String> onOpen;

  /// Called with the username whose Follow pill was tapped.
  final ValueChanged<String> onToggleFollow;

  static const double _avatar = 64;
  static const double _width = 88;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _avatar + 78,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: pages.length,
        separatorBuilder: (context, _) => const SizedBox(width: AppSpacing.lg),
        itemBuilder: (context, index) {
          final page = pages[index];
          return _Host(
            page: page,
            following: following.contains(page.username),
            onTap: () => onOpen(page.username),
            onToggleFollow: () => onToggleFollow(page.username),
          );
        },
      ),
    );
  }
}

/// One host: their picture over their handle, and a Follow pill.
class _Host extends StatelessWidget {
  const new({
    required this.page,
    required this.following,
    required this.onTap,
    required this.onToggleFollow,
  });

  final CommunityPageDto page;
  final bool following;
  final VoidCallback onTap;
  final VoidCallback onToggleFollow;

  @override
  Widget build(BuildContext context) {
    final ring = parseHexColor(page.color, context.colors.surfaceRaised);
    final name = page.displayName.isNotEmpty ? page.displayName : page.username;
    return SizedBox(
      width: HostRail._width,
      child: Column(
        children: [
          Semantics(
            button: true,
            label: '$name, ${page.upcoming} upcoming',
            excludeSemantics: true,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadii.md),
              child: SizedBox(
                width: HostRail._width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: ring, width: 2),
                      ),
                      child: ClipOval(
                        child: SizedBox(
                          width: HostRail._avatar - 8,
                          height: HostRail._avatar - 8,
                          child: SafeNetworkImage(
                            url: page.avatarUrl,
                            fallback: ColoredBox(
                              color: context.colors.surfaceRaised,
                              child: Center(
                                child: Text(
                                  _initial(name),
                                  style: AppType.title.copyWith(
                                    color: context.colors.textMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      page.username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.caption.copyWith(
                        color: context.colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          _FollowPill(following: following, name: name, onTap: onToggleFollow),
        ],
      ),
    );
  }

  static String _initial(String name) =>
      name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
}

/// Follow or Following, small enough to sit under a host's handle.
class _FollowPill extends StatelessWidget {
  const new({required this.following, required this.name, required this.onTap});

  final bool following;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = following ? colors.text : colors.onAccent;
    return Semantics(
      button: true,
      toggled: following,
      label: following ? 'Following $name. Tap to stop' : 'Follow $name',
      excludeSemantics: true,
      child: Material(
        color: following ? Colors.transparent : colors.accent,
        shape: StadiumBorder(
          side: following
              ? BorderSide(color: colors.borderStrong)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32, minWidth: 80),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              // Scales down rather than overflow under a narrow handle.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      following ? LucideIcons.check : LucideIcons.plus,
                      size: 14,
                      color: foreground,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      following ? 'Following' : 'Follow',
                      style: AppType.caption.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
