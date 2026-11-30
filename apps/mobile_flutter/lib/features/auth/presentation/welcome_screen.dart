import 'dart:async';

import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/brand_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether this phone has seen the welcome screen.
const String welcomeSeenKey = 'welcome_seen_v1';

/// Where the app opens: the welcome screen the very first time, Discover
/// after that. `bootstrap` reads the flag before the first frame and
/// overrides this; tests leave it on Discover.
final initialLocationProvider = Provider<String>((ref) => AppRoutes.discover);

/// The first screen on a new phone, at `/app/welcome`.
///
/// Three cards swipe through what the app is for, then it offers to
/// create an account, log in, or just look around. Shown once: any of
/// the three marks it seen.
class WelcomeScreen extends StatefulWidget {
  /// Creates the welcome screen.
  const new({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  static const List<(IconData, String, String)> _cards = [
    (
      LucideIcons.compass,
      'Everything on at Cavendish',
      'Club nights, talks, matches and fairs from every host, in one '
          'feed. Live ones pulse.',
    ),
    (
      LucideIcons.bellRing,
      'Never miss the start',
      'Save an event and get a reminder a day and an hour before, even '
          'with no data. Follow hosts to hear about new ones.',
    ),
    (
      LucideIcons.megaphone,
      'Host your own page',
      'One link for every event you run, in your colours, with a count '
          'of who opened it.',
    ),
  ];

  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _leave(String route) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(welcomeSeenKey, true);
    if (!mounted) return;
    context.go(AppRoutes.discover);
    if (route != AppRoutes.discover) unawaited(context.push(route));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const BrandMark(size: 36),
                const SizedBox(width: AppSpacing.sm),
                const Text('Event Tree', style: AppType.heading),
                const Spacer(),
                TextButton(
                  onPressed: () => unawaited(_leave(AppRoutes.discover)),
                  child: const Text('Skip'),
                ),
              ],
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: _cards.length,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (context, index) => _Card(card: _cards[index]),
              ),
            ),
            _Dots(count: _cards.length, current: _page),
            const SizedBox(height: AppSpacing.xl),
            SizedBox(
              height: AppSpacing.touch + 4,
              child: FilledButton(
                onPressed: () => unawaited(_leave(AppRoutes.signUp)),
                child: const Text('Create an account'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: AppSpacing.touch + 4,
              child: OutlinedButton(
                onPressed: () => unawaited(_leave(AppRoutes.signIn)),
                child: const Text('I have an account'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => unawaited(_leave(AppRoutes.discover)),
              child: const Text('Just browse for now'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One swipe card: a big icon in a glowing ring, a heading and a line.
class _Card extends StatelessWidget {
  const new({required this.card});

  final (IconData, String, String) card;

  @override
  Widget build(BuildContext context) {
    final (icon, title, line) = card;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: context.colors.accent.withValues(alpha: 0.14),
            boxShadow: [
              BoxShadow(
                color: context.colors.accent.withValues(alpha: 0.25),
                blurRadius: 48,
              ),
            ],
          ),
          child: Icon(icon, size: 56, color: context.colors.accentInk),
        ),
        const SizedBox(height: AppSpacing.xxl),
        Text(title, style: AppType.display, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.md),
        Text(
          line,
          textAlign: TextAlign.center,
          style: AppType.body.copyWith(color: context.colors.textMuted),
        ),
      ],
    );
  }
}

/// Which card is showing; the current dot stretches into a pill.
class _Dots extends StatelessWidget {
  const new({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Card ${current + 1} of $count',
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: AppMotion.normal,
            curve: AppMotion.easeOut,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == current ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == current
                  ? context.colors.accent
                  : context.colors.border,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
          ),
      ],
    ),
  );
}
