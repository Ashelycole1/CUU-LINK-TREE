import 'dart:async';

import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/widgets/async_view.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// What Saved and Updates show when nobody is signed in.
///
/// Saved events and follows live on the account, so there is nothing to
/// show without one; this says why and offers to log in, then comes
/// back to [from].
class SignInPrompt extends StatelessWidget {
  /// Explains that [what] needs a sign-in.
  const new({required this.what, required this.from, super.key});

  /// What is behind the sign-in, e.g. "your saved events".
  final String what;

  /// The path to come back to afterwards.
  final String from;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: LucideIcons.lock,
    heading: 'Log in to see $what',
    message:
        'Saved events and the hosts you follow are kept on your account. '
        'Only you can see them, here and on the web.',
    action: FilledButton(
      onPressed: () => unawaited(context.push(AppRoutes.signInFrom(from))),
      child: const Text('Log in'),
    ),
  );
}
