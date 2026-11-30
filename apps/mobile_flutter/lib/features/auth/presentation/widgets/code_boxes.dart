import 'package:event_tree/core/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// How many digits an emailed code has.
const int codeLength = 6;

/// Six boxes over one hidden field, so typing, pasting and the phone's
/// one-time-code autofill all work like a normal text field.
class CodeBoxes extends StatelessWidget {
  /// Shows what [controller] holds as six boxes.
  const new({
    required this.controller,
    required this.focus,
    required this.busy,
    required this.error,
    required this.onChanged,
    super.key,
  });

  /// Holds the digits typed so far.
  final TextEditingController controller;

  /// Focus for the hidden field; tapping a box asks for it.
  final FocusNode focus;

  /// Locks the boxes while the code is being checked.
  final bool busy;

  /// Paints the boxes red after a wrong code.
  final bool error;

  /// Called with the digits after every change.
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
    return AnimatedScale(
      scale: current ? 1.08 : 1,
      duration: AppMotion.normal,
      curve: AppMotion.easeOut,
      child: AnimatedContainer(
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
      ),
    );
  }
}
