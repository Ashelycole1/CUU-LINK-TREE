import 'dart:async';

import 'package:event_tree/core/network/api_error.dart';
import 'package:event_tree/core/router/app_router.dart';
import 'package:event_tree/core/theme/tokens.dart';
import 'package:event_tree/core/widgets/app_logo.dart';
import 'package:event_tree/core/widgets/entrance.dart';
import 'package:event_tree/data/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Where the browser hands back after "Continue with Google", at
/// `/app/oauth?verifier=`.
///
/// Swaps the verifier for a session, then goes where the person was
/// heading: their Dashboard, a fresh handle for a new host, or back.
class OAuthReturnScreen extends ConsumerStatefulWidget {
  /// Finishes the sign-in that ended with [verifier].
  const new({required this.verifier, super.key});

  /// The one-time code from the browser, or empty if it was missing.
  final String verifier;

  @override
  ConsumerState<OAuthReturnScreen> createState() => _OAuthReturnScreenState();
}

class _OAuthReturnScreenState extends ConsumerState<OAuthReturnScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_finish());
  }

  Future<void> _finish() async {
    if (widget.verifier.isEmpty) {
      setState(() => _error = 'Google sign-in did not finish. Try again.');
      return;
    }
    try {
      final result = await ref
          .read(authProvider.notifier)
          .finishGoogle(widget.verifier);
      if (!mounted) return;
      final needsPage = ref.read(authProvider).value?.needsUsername ?? true;
      context.go(
        result.host && needsPage
            ? AppRoutes.claimUsername
            : AppRoutes.safeReturn(result.from) ??
                  (needsPage ? AppRoutes.discover : AppRoutes.dashboard),
      );
    } on ApiError catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PopIn(child: AppLogo(size: 72, glow: true)),
              const SizedBox(height: AppSpacing.xl),
              if (_error == null) ...[
                const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(height: AppSpacing.md),
                const Text('Finishing Google sign-in…', style: AppType.title),
              ] else ...[
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: AppType.body.copyWith(color: context.colors.danger),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: () => context.go(AppRoutes.signIn),
                  child: const Text('Back to log in'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// The Google "G", drawn so no image or extra package is needed.
class GoogleMark extends StatelessWidget {
  /// Draws the mark [size] logical pixels square.
  const new({this.size = 20, super.key});

  /// Width and height.
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _GPainter());
}

class _GPainter extends CustomPainter {
  const new();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    Paint arc(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    // Angles in radians, clockwise from three o'clock.
    canvas
      ..drawArc(rect, -0.75, -1.6, false, arc(const Color(0xFFEA4335)))
      ..drawArc(rect, -2.35, -1.55, false, arc(const Color(0xFFFBBC05)))
      ..drawArc(rect, 2.3, -1.6, false, arc(const Color(0xFF34A853)))
      ..drawArc(rect, 0.7, -0.7, false, arc(const Color(0xFF4285F4)))
      ..drawRect(
        Rect.fromLTWH(
          size.width / 2,
          size.height / 2 - stroke / 2,
          size.width / 2 - stroke / 4,
          stroke,
        ),
        Paint()..color = const Color(0xFF4285F4),
      );
  }

  @override
  bool shouldRepaint(_GPainter old) => false;
}
