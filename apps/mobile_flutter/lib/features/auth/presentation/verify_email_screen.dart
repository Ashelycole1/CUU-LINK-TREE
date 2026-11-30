import 'dart:async';

import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/brand_mark.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// How many digits the emailed code has.
const int codeLength = 6;

/// How long before another code can be asked for.
const Duration resendWait = Duration(seconds: 30);

/// Entering the emailed sign-up code at `/app/verify`.
///
/// Six boxes fill as the digits are typed or pasted, and the code is
/// checked the moment the sixth one lands, so there is nothing else to
/// press. "Send a new code" counts down instead of being spammable.
/// A host who picked a handle on the account screen ([claim]) gets their
/// page claimed straight after.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  /// Checks the code sent to [email], then returns to [from] if set.
  const new({
    required this.email,
    this.from,
    this.claim,
    this.pageName,
    super.key,
  });

  /// The address the code went to.
  final String email;

  /// The path to go back to once verified, if any.
  final String? from;

  /// The handle to claim once verified, for a new host.
  final String? claim;

  /// The page name that goes with [claim].
  final String? pageName;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;
  String? _note;
  int _wait = resendWait.inSeconds;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    _focus.dispose();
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

  void _typed(String value) {
    setState(() => _error = null);
    if (value.length == codeLength) unawaited(_submit());
  }

  Future<void> _submit() async {
    if (_busy || _code.text.length != codeLength) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .verifyEmail(email: widget.email, otp: _code.text);
      final claim = widget.claim;
      if (claim != null && claim.isNotEmpty) {
        await ref
            .read(authProvider.notifier)
            .claimUsername(claim, displayName: widget.pageName);
        if (mounted) context.go(AppRoutes.dashboard);
        return;
      }
      if (!mounted) return;
      final hasPage = !(ref.read(authProvider).value?.needsUsername ?? true);
      context.go(
        AppRoutes.safeReturn(widget.from) ??
            (hasPage ? AppRoutes.dashboard : AppRoutes.discover),
      );
    } on ApiError catch (error) {
      if (!mounted) return;
      _code.clear();
      setState(() => _error = error.message);
      _focus.requestFocus();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_busy || _wait > 0) return;
    setState(() {
      _error = null;
      _note = null;
    });
    try {
      await ref.read(authProvider.notifier).resendCode(widget.email);
      if (!mounted) return;
      setState(() {
        _note = 'A new code is on its way.';
        _startCountdown();
      });
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          tooltip: 'Back',
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.signUp),
        ),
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
            const BrandMark(size: 56),
            const SizedBox(height: AppSpacing.lg),
            Semantics(
              header: true,
              child: const Text('Check your email', style: AppType.display),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Enter the 6-digit code we sent to '),
                  TextSpan(
                    text: widget.email,
                    style: TextStyle(
                      color: context.colors.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const TextSpan(text: '. It lasts 15 minutes.'),
                ],
              ),
              style: AppType.body.copyWith(color: context.colors.textMuted),
            ),
            const SizedBox(height: AppSpacing.xl),
            _CodeBoxes(
              controller: _code,
              focus: _focus,
              busy: _busy,
              error: _error != null,
              onChanged: _typed,
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_busy)
              Row(
                children: [
                  const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    widget.claim == null
                        ? 'Checking…'
                        : 'Checking, then making your page…',
                    style: AppType.body,
                  ),
                ],
              ),
            if (_error != null)
              Text(
                _error!,
                style: AppType.body.copyWith(color: context.colors.danger),
              ),
            if (_note != null && _error == null && !_busy)
              Text(
                _note!,
                style: AppType.body.copyWith(color: context.colors.success),
              ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _wait > 0 || _busy ? null : _resend,
                icon: const Icon(LucideIcons.rotateCw, size: 16),
                label: Text(
                  _wait > 0
                      ? 'Send a new code in ${_wait}s'
                      : 'Send a new code',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Six boxes over one hidden field, so typing, pasting and the phone's
/// one-time-code autofill all work like a normal text field.
class _CodeBoxes extends StatelessWidget {
  const new({
    required this.controller,
    required this.focus,
    required this.busy,
    required this.error,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool busy;
  final bool error;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Stack(
      children: [
        Opacity(
          opacity: 0,
          child: TextField(
            controller: controller,
            focusNode: focus,
            autofocus: true,
            enabled: !busy,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(codeLength),
            ],
            onChanged: onChanged,
            decoration: const InputDecoration(labelText: 'Code'),
          ),
        ),
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: focus.requestFocus,
            child: ListenableBuilder(
              listenable: Listenable.merge([controller, focus]),
              builder: (context, _) => ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 0; i < codeLength; i++) ...[
                      if (i > 0) const SizedBox(width: AppSpacing.sm),
                      Expanded(child: _box(context, i)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _box(BuildContext context, int index) {
    final text = controller.text;
    final filled = index < text.length;
    final current =
        focus.hasFocus && index == text.length.clamp(0, codeLength - 1);
    final border = error
        ? context.colors.danger
        : current
        ? context.colors.accent
        : filled
        ? context.colors.borderStrong
        : context.colors.border;
    return AnimatedContainer(
      duration: AppMotion.fast,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: border, width: current ? 2 : 1),
      ),
      child: AnimatedScale(
        scale: filled ? 1 : 0.6,
        duration: AppMotion.fast,
        child: Text(filled ? text[index] : '', style: AppType.heading),
      ),
    );
  }
}
