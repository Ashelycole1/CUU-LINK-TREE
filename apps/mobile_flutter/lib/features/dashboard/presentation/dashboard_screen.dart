import 'dart:async';

import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/async_view.dart';
import 'package:event_tree/core/widgets/safe_network_image.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:event_tree/features/dashboard/application/dashboard_providers.dart';
import 'package:event_tree/features/dashboard/presentation/widgets/analytics_panel.dart';
import 'package:event_tree/features/dashboard/presentation/widgets/appearance_editor.dart';
import 'package:event_tree/features/dashboard/presentation/widgets/my_events_list.dart';
import 'package:event_tree/features/dashboard/presentation/widgets/my_page_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Which part of the dashboard is showing.
enum DashboardSection {
  /// The host's events.
  events('Events'),

  /// The page's colours, buttons and font.
  look('Look'),

  /// Views and clicks.
  stats('Stats'),

  /// The public page: its link, and what visitors will find.
  page('My page');

  new(this.label);

  /// What the tab says.
  final String label;
}

/// The Host tab at `/admin`, the same path as the web dashboard.
///
/// This is the host side of the app; the other tabs are the viewer side.
/// Four parts: the events, how the page looks, what it is doing, and the
/// page itself. Anyone not signed in sees why they might want to be,
/// rather than a log-in wall with no explanation.
class DashboardScreen extends ConsumerStatefulWidget {
  /// Creates the Dashboard tab.
  const new({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  DashboardSection _section = DashboardSection.events;

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AsyncView<AuthState>(
          value: auth,
          onRetry: () => ref.invalidate(authProvider),
          data: (state) {
            if (!state.isSignedIn) return const _NotAHost();
            if (state.needsUsername) return const _NoPageYet();
            return _Dashboard(
              username: state.username,
              section: _section,
              onSection: (section) => setState(() => _section = section),
            );
          },
        ),
      ),
    );
  }
}

/// The dashboard proper.
class _Dashboard extends StatelessWidget {
  const new({
    required this.username,
    required this.section,
    required this.onSection,
  });

  final String username;
  final DashboardSection section;
  final ValueChanged<DashboardSection> onSection;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: _HostHeader(username: username),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: SegmentedButton<DashboardSection>(
            segments: [
              for (final value in DashboardSection.values)
                ButtonSegment<DashboardSection>(
                  value: value,
                  label: Text(value.label),
                ),
            ],
            selected: {section},
            showSelectedIcon: false,
            onSelectionChanged: (selection) => onSection(selection.first),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Expanded(
          child: switch (section) {
            DashboardSection.events => const MyEventsList(),
            DashboardSection.look => const AppearanceEditor(),
            DashboardSection.stats => const AnalyticsPanel(),
            DashboardSection.page => MyPagePanel(username: username),
          },
        ),
      ],
    );
  }
}

/// Who is hosting: avatar, page name and handle, with a shortcut to
/// the public page.
class _HostHeader extends ConsumerWidget {
  const new({required this.username});

  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider).value;
    final name = (profile?.displayName ?? '').trim();
    return Row(
      children: [
        ClipOval(
          child: SizedBox.square(
            dimension: 48,
            child: SafeNetworkImage(
              url: profile?.avatarUrl ?? '',
              fallback: ColoredBox(
                color: context.colors.surfaceRaised,
                child: Icon(LucideIcons.user, color: context.colors.textMuted),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hosting',
                style: AppType.caption.copyWith(
                  color: context.colors.accentInk,
                ),
              ),
              Semantics(
                header: true,
                child: Text(
                  name.isEmpty ? '@$username' : name,
                  style: AppType.heading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (name.isNotEmpty)
                Text(
                  '@$username',
                  style: AppType.body.copyWith(color: context.colors.textMuted),
                ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'View my page',
          onPressed: () => unawaited(context.push(AppRoutes.page(username))),
          icon: const Icon(LucideIcons.externalLink),
        ),
      ],
    );
  }
}

/// Nobody is signed in.
class _NotAHost extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: LucideIcons.megaphone,
    heading: 'Host your events',
    message:
        'Run your event page from your phone: post events, change how '
        'the page looks and see how many people opened it.',
    action: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(
          onPressed: () => unawaited(
            context.push(
              Uri(
                path: AppRoutes.signUp,
                queryParameters: {'host': '1'},
              ).toString(),
            ),
          ),
          child: const Text('Create a page'),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: () => unawaited(context.push(AppRoutes.signIn)),
          child: const Text('I already have one'),
        ),
      ],
    ),
  );
}

/// Signed in, but no handle claimed yet, so there is no page.
class _NoPageYet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: LucideIcons.atSign,
    heading: 'Pick a handle first',
    message:
        'Your handle becomes your page address. Nothing can be '
        'posted until there is a page to post it on.',
    action: FilledButton(
      onPressed: () => context.go(AppRoutes.claimUsername),
      child: const Text('Pick a handle'),
    ),
  );
}
