import 'package:event_tree/core/auth/neon_auth_session.dart';
import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:event_tree/features/auth/presentation/widgets/auth_field.dart';
import 'package:event_tree/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Logging in at `/app/signin`.
///
/// Hosts log in to run their page; anyone logs in to keep saved events
/// and follows on their account. Reached from Profile, or from Save and
/// Follow with [from] set, which is where it goes back to afterwards.
class SignInScreen extends ConsumerStatefulWidget {
  /// Creates the log-in screen, returning to [from] when it is set.
  const new({this.from, super.key});

  /// The path to go back to once signed in, if any.
  final String? from;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .signIn(email: _email.text.trim(), password: _password.text);
      if (!mounted) return;
      final auth = ref.read(authProvider).value;
      // Came from Save or Follow: back there, page or not.
      final back = AppRoutes.safeReturn(widget.from);
      context.go(
        back ??
            (auth?.needsUsername ?? false
                ? AppRoutes.claimUsername
                : AppRoutes.dashboard),
      );
    } on ApiError catch (error) {
      if (!mounted) return;
      if (error.code == emailNotVerified) {
        context.go(
          Uri(
            path: AppRoutes.verifyEmail,
            queryParameters: {
              'email': _email.text.trim(),
              'from': ?widget.from,
            },
          ).toString(),
        );
        return;
      }
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Log in',
      subtitle: widget.from != null
          ? 'Your saved events and follows are kept on your account. '
                'Only you can see them, here and on the web.'
          : 'Run your page, and keep your saved events and follows.',
      children: [
        AutofillGroup(
          child: Column(
            children: [
              AuthField(
                label: 'Email',
                controller: _email,
                hint: 'you@cavendish.ac.ug',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
              ),
              AuthField(
                label: 'Password',
                controller: _password,
                obscure: true,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        AuthErrorNote(_error),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Logging in…' : 'Log in'),
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton(
          onPressed: _busy
              ? null
              : () => context.go(
                  Uri(
                    path: AppRoutes.signUp,
                    queryParameters: {'from': ?widget.from},
                  ).toString(),
                ),
          child: const Text('No account yet? Create one'),
        ),
      ],
    );
  }
}
