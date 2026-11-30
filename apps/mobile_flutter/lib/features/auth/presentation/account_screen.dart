import 'dart:async';
import 'dart:math' as math;

import 'package:event_tree/core/auth/neon_auth_session.dart';
import 'package:event_tree/core/config/env.dart';
import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/app_logo.dart';
import 'package:event_tree/core/widgets/entrance.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:event_tree/data/repositories/auth_repository.dart';
import 'package:event_tree/features/auth/presentation/oauth_return_screen.dart';
import 'package:event_tree/features/auth/presentation/widgets/password_checks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

/// Which form the account screen shows.
enum AccountMode {
  /// Email and password for an existing account.
  logIn,

  /// A new account, with a page of your own if you host events.
  join,
}

/// Logging in and creating an account, on one screen at `/app/signin`
/// and `/app/signup`.
///
/// A switch at the top flips between the two without leaving the
/// screen, so someone who picked the wrong one does not start over.
/// Everything answers as it is typed: the email gets a tick when it
/// looks right, the password shows what it still needs, and a host's
/// handle is checked against the server before they commit to it.
class AccountScreen extends ConsumerStatefulWidget {
  /// Opens on [mode]; [from] is where to go back to afterwards, and
  /// [host] starts the new-account form with the page switch on.
  const new({
    this.mode = AccountMode.logIn,
    this.from,
    this.host = false,
    super.key,
  });

  /// The form shown first.
  final AccountMode mode;

  /// The path to return to once signed in, if any.
  final String? from;

  /// Whether a new account starts with "I host events" on.
  final bool host;

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  static final RegExp _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  late AccountMode _mode = widget.mode;
  late bool _host = widget.host;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _handle = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  bool _googleBusy = false;
  String? _error;
  int _errors = 0;
  Timer? _checkTimer;
  _Handle _handleState = const _Handle.idle();

  bool get _joining => _mode == AccountMode.join;
  String? get _back => AppRoutes.safeReturn(widget.from);

  @override
  void initState() {
    super.initState();
    for (final controller in [_name, _email, _password]) {
      controller.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    for (final controller in [_name, _email, _password, _handle]) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _emailOk => _emailShape.hasMatch(_email.text.trim());

  bool get _ready {
    if (!_emailOk) return false;
    if (!_joining) return _password.text.isNotEmpty;
    return _name.text.trim().isNotEmpty &&
        _password.text.length >= 8 &&
        (!_host || _handleState.available);
  }

  void _fail(String message) => setState(() {
    _error = message;
    _errors++;
  });

  void _switchTo(AccountMode mode) => setState(() {
    _mode = mode;
    _error = null;
  });

  void _onHandle(String value) {
    _checkTimer?.cancel();
    final handle = value.trim().toLowerCase();
    setState(
      () => _handleState = handle.length < 2
          ? const _Handle.idle()
          : const _Handle.checking(),
    );
    if (handle.length < 2) return;
    _checkTimer = Timer(
      const Duration(milliseconds: 400),
      () => unawaited(_checkHandle(handle)),
    );
  }

  Future<void> _checkHandle(String handle) async {
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .checkUsername(handle);
      if (!mounted || _handle.text.trim().toLowerCase() != handle) return;
      setState(
        () => _handleState = result.available
            ? const _Handle.free()
            : _Handle.taken(
                result.reason.isEmpty ? 'That one is taken.' : result.reason,
              ),
      );
    } on ApiError {
      if (mounted) setState(() => _handleState = const _Handle.idle());
    }
  }

  Future<void> _submit() async {
    if (_busy || !_ready) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await (_joining ? _join() : _logIn());
    } on ApiError catch (error) {
      if (!mounted) return;
      if (error.code == emailNotVerified) return _verify();
      _fail(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Opens Google in the browser; the app picks up again at
  /// `/app/oauth` when the browser hands back.
  Future<void> _google() async {
    setState(() {
      _googleBusy = true;
      _error = null;
    });
    try {
      final url = await ref
          .read(authProvider.notifier)
          .startGoogle(from: _back, host: _joining && _host);
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) _fail("Couldn't open the browser for Google sign-in.");
    } on ApiError catch (error) {
      if (mounted) _fail(error.message);
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Future<void> _logIn() async {
    await ref
        .read(authProvider.notifier)
        .signIn(email: _email.text.trim(), password: _password.text);
    if (!mounted) return;
    final hasPage = !(ref.read(authProvider).value?.needsUsername ?? true);
    context.go(_back ?? (hasPage ? AppRoutes.dashboard : AppRoutes.discover));
  }

  Future<void> _join() async {
    final signedIn = await ref
        .read(authProvider.notifier)
        .signUp(
          email: _email.text.trim(),
          password: _password.text,
          name: _name.text.trim(),
        );
    if (!mounted) return;
    if (!signedIn) return _verify();
    if (_host) {
      await ref
          .read(authProvider.notifier)
          .claimUsername(_handleText, displayName: _name.text.trim());
      if (mounted) context.go(AppRoutes.dashboard);
      return;
    }
    context.go(_back ?? AppRoutes.discover);
  }

  String get _handleText => _handle.text.trim().toLowerCase();

  void _verify() => context.go(
    Uri(
      path: AppRoutes.verifyEmail,
      queryParameters: {
        'email': _email.text.trim(),
        'from': ?_back,
        if (_joining && _host) 'claim': _handleText,
        if (_joining && _host) 'name': _name.text.trim(),
      },
    ).toString(),
  );

  void _browse() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(_back ?? AppRoutes.discover);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.x),
          tooltip: 'Close',
          onPressed: _browse,
        ),
        actions: const [ThemeToggle()],
      ),
      body: SafeArea(
        child: AutofillGroup(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              for (final (index, child) in <Widget>[
                _Header(joining: _joining, host: _host),
                const SizedBox(height: AppSpacing.xl),
                _ModeSwitch(mode: _mode, onChanged: _switchTo),
                const SizedBox(height: AppSpacing.xl),
                _GoogleButton(
                  busy: _googleBusy,
                  onPressed: _busy || _googleBusy
                      ? null
                      : () => unawaited(_google()),
                ),
                const SizedBox(height: AppSpacing.lg),
                const _OrLine(),
                const SizedBox(height: AppSpacing.lg),
                ..._fields(context),
                _Shake(key: ValueKey(_errors), child: _ErrorLine(_error)),
                const SizedBox(height: AppSpacing.sm),
                _SubmitButton(
                  label: _joining
                      ? (_host ? 'Create my page' : 'Create account')
                      : 'Log in',
                  busyLabel: _joining ? 'Creating…' : 'Logging in…',
                  busy: _busy,
                  enabled: _ready,
                  onPressed: () => unawaited(_submit()),
                ),
                const SizedBox(height: AppSpacing.lg),
                Center(
                  child: TextButton(
                    onPressed: _busy ? null : _browse,
                    child: const Text('Not now, just browse'),
                  ),
                ),
              ].indexed)
                Entrance(index: index, child: child),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(BuildContext context) => [
    AnimatedSize(
      duration: AppMotion.normal,
      curve: AppMotion.easeOut,
      alignment: Alignment.topCenter,
      child: _joining
          ? Column(
              children: [
                _HostSwitch(
                  value: _host,
                  onChanged: (value) => setState(() => _host = value),
                ),
                const SizedBox(height: AppSpacing.lg),
                _Field(
                  controller: _name,
                  label: _host ? 'Page name' : 'Your name',
                  hint: _host ? 'e.g. Sunset Run Club' : 'What people call you',
                  icon: _host ? LucideIcons.megaphone : LucideIcons.user,
                  capitalization: TextCapitalization.words,
                  autofill: _host
                      ? AutofillHints.organizationName
                      : AutofillHints.name,
                ),
                if (_host) _handleField(context),
              ],
            )
          : const SizedBox(width: double.infinity),
    ),
    _Field(
      controller: _email,
      label: 'Email',
      hint: 'you@example.com',
      icon: LucideIcons.mail,
      keyboard: TextInputType.emailAddress,
      autofill: AutofillHints.email,
      trailing: _Tick(visible: _emailOk),
    ),
    _Field(
      controller: _password,
      label: 'Password',
      hint: _joining ? 'At least 8 characters' : 'Your password',
      icon: LucideIcons.lock,
      obscure: !_showPassword,
      autofill: _joining ? AutofillHints.newPassword : AutofillHints.password,
      onSubmitted: (_) => unawaited(_submit()),
      trailing: IconButton(
        tooltip: _showPassword ? 'Hide password' : 'Show password',
        icon: Icon(
          _showPassword ? LucideIcons.eyeOff : LucideIcons.eye,
          size: 18,
        ),
        onPressed: () => setState(() => _showPassword = !_showPassword),
      ),
    ),
    AnimatedSize(
      duration: AppMotion.normal,
      curve: AppMotion.easeOut,
      child: _joining
          ? PasswordChecks(password: _password.text)
          : Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: _busy ? null : _forgot,
                child: const Text('Forgot password?'),
              ),
            ),
    ),
  ];

  void _forgot() {
    final email = _email.text.trim();
    final query = {
      if (email.isNotEmpty) 'email': email,
      if (widget.from != null) 'from': widget.from!,
    };
    unawaited(
      context.push(
        Uri(
          path: AppRoutes.forgotPassword,
          queryParameters: query.isEmpty ? null : query,
        ).toString(),
      ),
    );
  }

  Widget _handleField(BuildContext context) {
    final host = Env.apiBaseUrl.replaceFirst(RegExp('^https?://'), '');
    final handle = _handleText.isEmpty ? 'yourname' : _handleText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Field(
          controller: _handle,
          label: 'Handle',
          hint: 'gdg',
          icon: LucideIcons.atSign,
          formatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9_-]')),
            LengthLimitingTextInputFormatter(30),
          ],
          onChanged: _onHandle,
          trailing: _HandleStatusIcon(state: _handleState),
          bottomGap: AppSpacing.xs,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: host.isEmpty ? '' : '$host/'),
                TextSpan(
                  text: handle,
                  style: TextStyle(
                    color: context.colors.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_handleState.message != null)
                  TextSpan(text: '  ·  ${_handleState.message}'),
              ],
            ),
            style: AppType.caption.copyWith(
              color: _handleState.problem
                  ? context.colors.danger
                  : context.colors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}

/// The mark and a heading that changes with the form.
class _Header extends StatelessWidget {
  const new({required this.joining, required this.host});

  final bool joining;
  final bool host;

  @override
  Widget build(BuildContext context) {
    final title = joining
        ? (host ? 'Start your page' : 'Join Event Tree')
        : 'Welcome back';
    final line = joining
        ? (host
              ? 'Post events, pick a look and see who opens them.'
              : 'Save events, follow hosts and get reminders. Only you '
                    'see what you keep.')
        : 'Your saved events, follows and page are where you left them.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PopIn(child: AppLogo()),
        const SizedBox(height: AppSpacing.lg),
        AnimatedSwitcher(
          duration: AppMotion.normal,
          child: Column(
            key: ValueKey(title),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: AppType.display),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                line,
                style: AppType.body.copyWith(color: context.colors.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Log in | Create account", with a pill that slides to the choice.
class _ModeSwitch extends StatelessWidget {
  const new({required this.mode, required this.onChanged});

  final AccountMode mode;
  final ValueChanged<AccountMode> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: AppSpacing.touch,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: context.colors.surfaceRaised,
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    child: Stack(
      children: [
        AnimatedAlign(
          duration: AppMotion.normal,
          curve: AppMotion.easeOut,
          alignment: mode == AccountMode.logIn
              ? Alignment.centerLeft
              : Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: 0.5,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.accent,
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (final (value, label) in const [
              (AccountMode.logIn, 'Log in'),
              (AccountMode.join, 'Create account'),
            ])
              Expanded(
                child: Semantics(
                  button: true,
                  selected: mode == value,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    onTap: () => onChanged(value),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: AppMotion.fast,
                        style: AppType.label.copyWith(
                          color: mode == value
                              ? context.colors.onAccent
                              : context.colors.textMuted,
                          fontWeight: FontWeight.w800,
                        ),
                        child: Text(label),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// "I host events": turns the new account into one with a page.
class _HostSwitch extends StatelessWidget {
  const new({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: AppMotion.normal,
    decoration: BoxDecoration(
      color: value
          ? context.colors.accent.withValues(alpha: 0.12)
          : context.colors.surface,
      borderRadius: BorderRadius.circular(AppRadii.lg),
      border: Border.all(
        color: value ? context.colors.accent : context.colors.border,
      ),
    ),
    // Its own Material, so the switch's ripple shows over the tint.
    child: Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        secondary: Icon(
          LucideIcons.megaphone,
          color: value ? context.colors.accentInk : context.colors.textMuted,
        ),
        title: const Text('I host events', style: AppType.title),
        subtitle: Text(
          value
              ? 'You get a page with its own link to post events on.'
              : 'For clubs, venues, teams and organisers. You can add one '
                    'later.',
          style: AppType.caption.copyWith(color: context.colors.textMuted),
        ),
      ),
    ),
  );
}

/// One input with an icon in front and something live at the end.
class _Field extends StatelessWidget {
  const new({
    required this.controller,
    required this.label,
    required this.icon,
    this.hint,
    this.keyboard,
    this.autofill,
    this.obscure = false,
    this.capitalization = TextCapitalization.none,
    this.formatters,
    this.trailing,
    this.onChanged,
    this.onSubmitted,
    this.bottomGap = AppSpacing.lg,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? hint;
  final TextInputType? keyboard;
  final String? autofill;
  final bool obscure;
  final TextCapitalization capitalization;
  final List<TextInputFormatter>? formatters;
  final Widget? trailing;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final double bottomGap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: bottomGap),
    child: TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      textCapitalization: capitalization,
      autocorrect: !obscure && keyboard != TextInputType.emailAddress,
      inputFormatters: formatters,
      autofillHints: autofill == null ? null : [autofill!],
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: AppType.body,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 18),
        suffixIcon: trailing,
      ),
    ),
  );
}

/// A green tick that pops in when a field looks right.
class _Tick extends StatelessWidget {
  const new({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: visible ? 1 : 0,
    duration: AppMotion.normal,
    curve: Curves.easeOutBack,
    child: Icon(
      LucideIcons.circleCheck,
      size: 18,
      color: context.colors.success,
      semanticLabel: visible ? 'Looks right' : null,
    ),
  );
}

/// Where a handle stands with the server.
@immutable
class _Handle {
  const new idle() : message = null, available = false, problem = false;
  const new checking()
    : message = 'Checking…',
      available = false,
      problem = false;
  const new free() : message = "It's yours", available = true, problem = false;
  const new taken(String this.message) : available = false, problem = true;

  final String? message;
  final bool available;
  final bool problem;
}

class _HandleStatusIcon extends StatelessWidget {
  const new({required this.state});

  final _Handle state;

  @override
  Widget build(BuildContext context) {
    if (state.message == 'Checking…') {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (state.problem) {
      return Icon(LucideIcons.circleX, size: 18, color: context.colors.danger);
    }
    return _Tick(visible: state.available);
  }
}

/// The main button, with a spinner while it works.
class _SubmitButton extends StatelessWidget {
  const new({
    required this.label,
    required this.busyLabel,
    required this.busy,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final String busyLabel;
  final bool busy;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PressScale(
    child: SizedBox(
      height: AppSpacing.touch + 4,
      child: FilledButton(
        onPressed: enabled && !busy ? onPressed : null,
        child: AnimatedSwitcher(
          duration: AppMotion.fast,
          child: busy
              ? Row(
                  key: const ValueKey('busy'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.colors.onAccent,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(busyLabel),
                  ],
                )
              : Text(label, key: ValueKey(label)),
        ),
      ),
    ),
  );
}

/// What went wrong, in red, or nothing.
class _ErrorLine extends StatelessWidget {
  const new(this.message);

  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              LucideIcons.circleAlert,
              size: 16,
              color: context.colors.danger,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: AppType.body.copyWith(color: context.colors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shakes its child once when it is rebuilt with a new key.
class _Shake extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 400),
      builder: (context, t, child) => Transform.translate(
        offset: Offset(math.sin(t * math.pi * 4) * 8 * t, 0),
        child: child,
      ),
      child: child,
    );
  }
}

/// "Continue with Google": one tap, no password, no emailed code.
class _GoogleButton extends StatelessWidget {
  const new({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => PressScale(
    child: SizedBox(
      height: AppSpacing.touch + 4,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: context.colors.surface,
          side: BorderSide(color: context.colors.borderStrong),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const GoogleMark(),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              child: Text(
                busy ? 'Opening Google…' : 'Continue with Google',
                style: AppType.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A rule with "or" in the middle, between Google and the email form.
class _OrLine extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Divider(color: context.colors.border, height: 1),
    );
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            'or with email',
            style: AppType.caption.copyWith(color: context.colors.textMuted),
          ),
        ),
        line,
      ],
    );
  }
}
