import 'dart:async';

import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/app_logo.dart';
import 'package:event_tree/core/widgets/entrance.dart';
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
  static const List<(IconData?, String, String)> _cards = [
    (
      null,
      'Every event near you',
      'Club nights, talks, matches, meetups and fairs from every host, in '
          'one feed. Live ones pulse.',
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
                Flexible(
                  child: AnimatedOpacity(
                    // The first card already shows the big logo.
                    opacity: _page == 0 ? 0 : 1,
                    duration: AppMotion.normal,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppLogo(size: 32),
                        SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            'Event Tree',
                            style: AppType.heading,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                const ThemeToggle(),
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
                itemBuilder: (context, index) => AnimatedBuilder(
                  animation: _pages,
                  builder: (context, child) {
                    final page =
                        _pages.hasClients && _pages.position.haveDimensions
                        ? _pages.page ?? _page.toDouble()
                        : _page.toDouble();
                    final distance = (page - index).clamp(-1.0, 1.0);
                    return Opacity(
                      opacity: 1 - distance.abs() * 0.6,
                      child: Transform.scale(
                        scale: 1 - distance.abs() * 0.12,
                        child: Transform.rotate(
                          angle: distance * -0.06,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: _Card(card: _cards[index]),
                ),
              ),
            ),
            _Dots(count: _cards.length, current: _page),
            const SizedBox(height: AppSpacing.xl),
            Entrance(
              index: 3,
              child: PressScale(
                child: SizedBox(
                  height: AppSpacing.touch + 4,
                  child: FilledButton(
                    onPressed: () => unawaited(_leave(AppRoutes.signUp)),
                    child: const Text('Create an account'),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Entrance(
              index: 4,
              child: PressScale(
                child: SizedBox(
                  height: AppSpacing.touch + 4,
                  child: OutlinedButton(
                    onPressed: () => unawaited(_leave(AppRoutes.signIn)),
                    child: const Text('I have an account'),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Entrance(
              index: 5,
              child: TextButton(
                onPressed: () => unawaited(_leave(AppRoutes.discover)),
                child: const Text('Just browse for now'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// One swipe card: the logo or a big icon in a glowing ring, a heading
/// and a line.
class _Card extends StatelessWidget {
  const new({required this.card});

  final (IconData?, String, String) card;

  @override
  Widget build(BuildContext context) {
    final (icon, title, line) = card;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon == null) ...[
          const PopIn(child: AppLogo(size: 132, glow: true)),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Event Tree',
            style: AppType.heading.copyWith(color: context.colors.accentInk),
          ),
        ] else
          PopIn(
            child: Container(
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
          ),
        const SizedBox(height: AppSpacing.xxl),
        Entrance(
          index: 2,
          child: Text(
            title,
            style: AppType.display,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Entrance(
          index: 4,
          child: Text(
            line,
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(color: context.colors.textMuted),
          ),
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
