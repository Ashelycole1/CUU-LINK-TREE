import 'package:event_tree/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Whether [password] is long enough for the server (8 characters).
bool passwordLongEnough(String password) => password.length >= 8;

/// Whether [password] meets every check [PasswordChecks] shows.
bool passwordStrong(String password) =>
    passwordLongEnough(password) &&
    RegExp('[A-Za-z]').hasMatch(password) &&
    RegExp('[^A-Za-z]').hasMatch(password);

/// What a new password still needs, ticking off as it is typed, over
/// three bars that fill as it gets stronger.
class PasswordChecks extends StatelessWidget {
  /// Checks [password] as it is typed.
  const new({required this.password, super.key});

  /// What has been typed so far.
  final String password;

  @override
  Widget build(BuildContext context) {
    final checks = [
      ('At least 8 characters', password.length >= 8),
      ('A letter', RegExp('[A-Za-z]').hasMatch(password)),
      ('A number or symbol', RegExp('[^A-Za-z]').hasMatch(password)),
    ];
    final met = checks.where((check) => check.$2).length;
    final colour = switch (met) {
      3 => context.colors.success,
      2 => context.colors.accent,
      _ => context.colors.danger,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: AnimatedContainer(
                    duration: AppMotion.normal,
                    height: 4,
                    decoration: BoxDecoration(
                      color: password.isNotEmpty && i < met
                          ? colour
                          : context.colors.border,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (label, ok) in checks)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Row(
                children: [
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    child: Icon(
                      ok ? LucideIcons.circleCheck : LucideIcons.circle,
                      key: ValueKey(ok),
                      size: 14,
                      color: ok
                          ? context.colors.success
                          : context.colors.textSubtle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    label,
                    style: AppType.caption.copyWith(
                      color: ok
                          ? context.colors.text
                          : context.colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
