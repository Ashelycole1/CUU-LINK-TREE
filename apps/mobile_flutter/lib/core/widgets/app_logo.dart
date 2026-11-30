import 'package:event_tree/core/theme/theme_mode.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The Event Tree logo: the same picture as the app icon on the phone's
/// home screen, as a rounded tile.
class AppLogo extends StatelessWidget {
  /// Shows the logo [size] logical pixels square.
  const new({this.size = 56, this.glow = false, super.key});

  /// Width and height.
  final double size;

  /// A soft accent glow behind the tile, for the welcome screen.
  final bool glow;

  @override
  Widget build(BuildContext context) => Align(
    // Keeps its own size even where a list stretches children wide.
    alignment: AlignmentDirectional.centerStart,
    widthFactor: 1,
    heightFactor: 1,
    child: Semantics(
      label: 'Event Tree',
      image: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.24),
          boxShadow: [
            if (glow)
              BoxShadow(
                color: context.colors.accent.withValues(alpha: 0.35),
                blurRadius: size * 0.5,
              ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.24),
          child: Image.asset(
            'assets/images/logo.png',
            width: size,
            height: size,
          ),
        ),
      ),
    ),
  );
}

/// A sun or moon button that flips the app between light and dark.
class ThemeToggle extends ConsumerWidget {
  /// Creates the toggle.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Use light mode' : 'Use dark mode',
      onPressed: () => ref
          .read(themeModeProvider.notifier)
          .choose(dark ? ThemeMode.light : ThemeMode.dark),
      icon: AnimatedSwitcher(
        duration: AppMotion.normal,
        transitionBuilder: (child, animation) => RotationTransition(
          turns: Tween<double>(begin: 0.75, end: 1).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: Icon(
          dark ? LucideIcons.sun : LucideIcons.moon,
          key: ValueKey(dark),
        ),
      ),
    );
  }
}
