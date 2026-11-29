import 'dart:async';

import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/util/links.dart';
import 'package:event_tree/data/models/event.dart';
import 'package:event_tree/features/dashboard/application/dashboard_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The host's own public page, seen from the host side: its address,
/// ways to hand it out, and what visitors will find on it.
class MyPagePanel extends ConsumerWidget {
  /// Shows the page that lives at [username].
  const new({required this.username, super.key});

  /// The host's handle.
  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = Links.pageUrl(username);
    final events = ref.watch(myEventsProvider).value ?? const <EventDto>[];
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        _AddressCard(username: username, url: url),
        const SizedBox(height: AppSpacing.xl),
        const Text('What visitors see', style: AppType.title),
        const SizedBox(height: AppSpacing.md),
        _Counts(events: events),
        const SizedBox(height: AppSpacing.xl),
        OutlinedButton.icon(
          onPressed: () => unawaited(context.push(AppRoutes.page(username))),
          icon: const Icon(LucideIcons.eye),
          label: const Text('Preview as a visitor'),
        ),
      ],
    );
  }
}

/// The page address with Share and Copy.
class _AddressCard extends StatelessWidget {
  const new({required this.username, required this.url});

  final String username;
  final String url;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: url));
    messenger.showSnackBar(const SnackBar(content: Text('Link copied')));
  }

  @override
  Widget build(BuildContext context) {
    final shown = url.isEmpty
        ? AppRoutes.page(username)
        : url.replaceFirst(RegExp('^https?://'), '');
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: context.colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your link',
            style: AppType.caption.copyWith(color: context.colors.textMuted),
          ),
          const SizedBox(height: AppSpacing.xs),
          SelectableText(shown, style: AppType.title),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: url.isEmpty
                      ? null
                      : () => unawaited(Links.share(url, title: '@$username')),
                  icon: const Icon(LucideIcons.share2),
                  label: const Text('Share'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: url.isEmpty
                      ? null
                      : () => unawaited(_copy(context)),
                  icon: const Icon(LucideIcons.copy),
                  label: const Text('Copy'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Upcoming, past and hidden event counts.
class _Counts extends StatelessWidget {
  const new({required this.events});

  final List<EventDto> events;

  @override
  Widget build(BuildContext context) {
    final shown = events.where((e) => !e.hidden);
    final upcoming = shown.where((e) => e.status != EventStatus.past).length;
    final past = shown.where((e) => e.status == EventStatus.past).length;
    final hidden = events.length - shown.length;
    return Row(
      children: [
        Expanded(
          child: _Count(value: upcoming, label: 'Up next'),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _Count(value: past, label: 'Past'),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _Count(value: hidden, label: 'Hidden'),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const new({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$value $label',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.colors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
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
