import 'dart:async';

import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/app_logo.dart';
import 'package:event_tree/core/widgets/entrance.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:event_tree/features/auth/presentation/verify_email_screen.dart';
import 'package:event_tree/features/auth/presentation/widgets/code_boxes.dart';
import 'package:event_tree/features/auth/presentation/widgets/password_checks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

final RegExp _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

/// Setting a new password at `/app/forgot`.
///
/// Two steps on one screen: the email, then the emailed code in six
/// boxes with the new password under it. A wrong code clears the boxes
/// and keeps the password; a right one signs the person straight in.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  /// Starts with [email] filled in, if the log-in form had one.
  const new({this.email, this.from, super.key});

  /// The address typed on the log-in form, if any.
  final String? email;

  /// The path to go back to once signed in, if any.
  final String? from;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  late final _email = TextEditingController(text: widget.email ?? '');
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _sent = false;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;
  int _wait = 0;
  Timer? _ticker;

  bool get _emailOk => _emailShape.hasMatch(_email.text.trim());

  bool get _ready =>
      _code.text.length == codeLength && passwordStrong(_password.text);

  void _togglePassword() => setState(() => _showPassword = !_showPassword);

  @override
  void initState() {
    super.initState();
    for (final field in [_email, _password]) {
      field.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _email.dispose();
    _code.dispose();
    _codeFocus.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _ticker?.cancel();
    _wait = resendWait.inSeconds;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  }

  Future<void> _send() async {
    if (_busy || !_emailOk) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).sendResetCode(_email.text.trim());
      if (!mounted) return;
      setState(() {
        _sent = true;
        _code.clear();
        _startCountdown();
      });
      _codeFocus.requestFocus();
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _typedCode(String value) {
    setState(() => _error = null);
    if (value.length == codeLength) _passwordFocus.requestFocus();
  }

  Future<void> _reset() async {
    if (_busy || !_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .resetPassword(
            email: _email.text.trim(),
            otp: _code.text,
            password: _password.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed. You are logged in.')),
      );
      final hasPage = !(ref.read(authProvider).value?.needsUsername ?? true);
      context.go(
        AppRoutes.safeReturn(widget.from) ??
            (hasPage ? AppRoutes.dashboard : AppRoutes.discover),
      );
    } on ApiError catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
      if (error.code.contains('OTP')) {
        _code.clear();
        _codeFocus.requestFocus();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changeEmail() => setState(() {
    _sent = false;
    _error = null;
    _ticker?.cancel();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        icon: const Icon(LucideIcons.arrowLeft),
        tooltip: 'Back',
        onPressed: () =>
            context.canPop() ? context.pop() : context.go(AppRoutes.signIn),
      ),
      actions: const [ThemeToggle()],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          const PopIn(child: AppLogo()),
          const SizedBox(height: AppSpacing.lg),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: AppMotion.easeOut,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0.15, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: _sent
                ? _CodeStep(key: const ValueKey('code'), state: this)
                : _EmailStep(key: const ValueKey('email'), state: this),
          ),
        ],
      ),
    ),
  );
}

/// Step one: which address to send the code to.
class _EmailStep extends StatelessWidget {
  const new({required this.state, super.key});

  final _ForgotPasswordScreenState state;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, child) in <Widget>[
        Semantics(
          header: true,
          child: const Text('Forgot your password?', style: AppType.display),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          "Enter the email you log in with and we'll send a 6-digit code to "
          'set a new one.',
          style: AppType.body.copyWith(color: context.colors.textMuted),
        ),
        const SizedBox(height: AppSpacing.xl),
        TextField(
          controller: state._email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => unawaited(state._send()),
          decoration: InputDecoration(
            labelText: 'Email',
            hintText: 'you@example.com',
            prefixIcon: const Icon(LucideIcons.mail, size: 20),
            suffixIcon: state._emailOk
                ? Icon(
                    LucideIcons.circleCheck,
                    size: 20,
                    color: context.colors.success,
                    semanticLabel: 'Looks right',
                  )
                : null,
          ),
        ),
        _Message(error: state._error),
        const SizedBox(height: AppSpacing.lg),
        _Button(
          label: 'Send code',
          busyLabel: 'Sending…',
          busy: state._busy,
          onPressed: state._emailOk ? () => unawaited(state._send()) : null,
        ),
      ].indexed)
        Entrance(index: index + 1, child: child),
    ],
  );
}

/// Step two: the emailed code, then the new password.
class _CodeStep extends StatelessWidget {
  const new({required this.state, super.key});

  final _ForgotPasswordScreenState state;

  @override
  Widget build(BuildContext context) {
    final muted = AppType.body.copyWith(color: context.colors.textMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: const Text('Set a new password', style: AppType.display),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'If '),
              TextSpan(
                text: state._email.text.trim(),
                style: TextStyle(
                  color: context.colors.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const TextSpan(
                text:
                    ' has an account, a code is on its way. It lasts '
                    '15 minutes.',
              ),
            ],
          ),
          style: muted,
        ),
        const SizedBox(height: AppSpacing.xl),
        CodeBoxes(
          controller: state._code,
          focus: state._codeFocus,
          busy: state._busy,
          error: state._error != null,
          onChanged: state._typedCode,
        ),
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: state._password,
          focusNode: state._passwordFocus,
          obscureText: !state._showPassword,
          autofillHints: const [AutofillHints.newPassword],
          onSubmitted: (_) => unawaited(state._reset()),
          decoration: InputDecoration(
            labelText: 'New password',
            prefixIcon: const Icon(LucideIcons.lock, size: 20),
            suffixIcon: IconButton(
              tooltip: state._showPassword ? 'Hide password' : 'Show password',
              icon: Icon(
                state._showPassword ? LucideIcons.eyeOff : LucideIcons.eye,
                size: 18,
              ),
              onPressed: state._togglePassword,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        PasswordChecks(password: state._password.text),
        _Message(error: state._error),
        const SizedBox(height: AppSpacing.sm),
        _Button(
          label: 'Set new password',
          busyLabel: 'Saving…',
          busy: state._busy,
          onPressed: state._ready ? () => unawaited(state._reset()) : null,
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: state._wait > 0 || state._busy
                  ? null
                  : () => unawaited(state._send()),
              icon: const Icon(LucideIcons.rotateCw, size: 16),
              label: Text(
                state._wait > 0
                    ? 'Send a new code in ${state._wait}s'
                    : 'Send a new code',
              ),
            ),
            TextButton(
              onPressed: state._busy ? null : state._changeEmail,
              child: const Text('Use a different email'),
            ),
          ],
        ),
      ],
    );
  }
}

/// A red line under the form when the server said no.
class _Message extends StatelessWidget {
  const new({required this.error});

  final String? error;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: AppMotion.normal,
    child: error == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  LucideIcons.circleAlert,
                  size: 18,
                  color: context.colors.danger,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    error!,
                    style: AppType.body.copyWith(color: context.colors.danger),
                  ),
                ),
              ],
            ),
          ),
  );
}

/// The main button, with a spinner while it works.
class _Button extends StatelessWidget {
  const new({
    required this.label,
    required this.busyLabel,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final String busyLabel;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => PressScale(
    child: SizedBox(
      height: AppSpacing.touch + 4,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        child: busy
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(busyLabel),
                ],
              )
            : Text(label),
      ),
    ),
  );
}
