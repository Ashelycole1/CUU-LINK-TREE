import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:event_tree/features/auth/presentation/widgets/auth_field.dart';
import 'package:event_tree/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Creating an account at `/app/signup`.
///
/// For a host, two steps follow: the emailed code, then claiming a
/// username, which is what actually creates the page. Someone who came
/// from Save or Follow ([from] set) only needs the code, then goes back.
class SignUpScreen extends ConsumerStatefulWidget {
  /// Creates the sign-up screen, returning to [from] when it is set.
  const new({this.from, super.key});

  /// The path to go back to once signed up, if any.
  final String? from;

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// The three things the server would reject anyway, caught here so a
  /// phone on bad data does not spend a round trip finding out.
  String? _validate() {
    if (_name.text.trim().isEmpty) {
      return widget.from != null
          ? 'Enter your name.'
          : 'Enter the name of your club.';
    }
    if (!_email.text.trim().contains('@')) {
      return 'Enter a valid email address.';
    }
    if (_password.text.length < 8) {
      return 'Use at least 8 characters for your password.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final email = _email.text.trim();
    try {
      final signedIn = await ref
          .read(authProvider.notifier)
          .signUp(
            email: email,
            password: _password.text,
            name: _name.text.trim(),
          );
      if (!mounted) return;
      final back = AppRoutes.safeReturn(widget.from);
      context.go(
        signedIn
            ? back ?? AppRoutes.claimUsername
            : Uri(
                path: AppRoutes.verifyEmail,
                queryParameters: {'email': email, 'from': ?back},
              ).toString(),
      );
    } on ApiError catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: widget.from != null ? 'Create an account' : 'Create a page',
      subtitle: widget.from != null
          ? 'Save events and follow hosts. Only you can see them, here '
                'and on the web.'
          : 'For clubs, faculties and the guild. One page, every event '
                'you post, one link to share.',
      children: [
        AutofillGroup(
          child: Column(
            children: [
              AuthField(
                label: widget.from != null ? 'Your name' : 'Name',
                controller: _name,
                hint: widget.from != null ? 'Your name' : 'GDG Kampala',
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.organizationName],
              ),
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
                hint: 'At least 8 characters',
                obscure: true,
                autofillHints: const [AutofillHints.newPassword],
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        AuthErrorNote(_error),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Creating…' : 'Create account'),
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton(
          onPressed: _busy
              ? null
              : () => context.go(switch (widget.from) {
                  final String from => AppRoutes.signInFrom(from),
                  null => AppRoutes.signIn,
                }),
          child: const Text('Already have one? Log in'),
        ),
      ],
    );
  }
}
