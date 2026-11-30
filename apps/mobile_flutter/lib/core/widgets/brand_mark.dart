import 'package:event_tree/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Event Tree's ticket mark, drawn the same as the web logo (`Logo.tsx`)
/// and the launcher icon: a ticket with round notches and a torn line.
class BrandMark extends StatelessWidget {
  /// Draws the mark [size] logical pixels square.
  const new({this.size = 48, this.color, this.cutColor, super.key});

  /// Width and height.
  final double size;

  /// The ticket; the app's accent by default.
  final Color? color;

  /// The torn line; the page background by default.
  final Color? cutColor;

  @override
  Widget build(BuildContext context) => Align(
    // Keeps its own size even where a list stretches children wide.
    alignment: AlignmentDirectional.centerStart,
    widthFactor: 1,
    heightFactor: 1,
    child: Semantics(
      label: 'Event Tree',
      image: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _TicketPainter(
          color: color ?? context.colors.accent,
          cut: cutColor ?? Theme.of(context).scaffoldBackgroundColor,
        ),
      ),
    ),
  );
}

class _TicketPainter extends CustomPainter {
  const new({required this.color, required this.cut});

  final Color color;
  final Color cut;

  @override
  void paint(Canvas canvas, Size size) {
    // The web mark lives in a 32-unit box.
    canvas.scale(size.width / 32, size.height / 32);
    final body = Path()
      ..addRRect(RRect.fromLTRBR(4, 4, 28, 28, const Radius.circular(3)));
    final notches = Path()
      ..addOval(Rect.fromCircle(center: const Offset(4, 16), radius: 4))
      ..addOval(Rect.fromCircle(center: const Offset(28, 16), radius: 4));
    canvas.drawPath(
      Path.combine(PathOperation.difference, body, notches),
      Paint()..color = color,
    );
    final stroke = Paint()
      ..color = cut
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final (from, to) in const [(8.0, 11.0), (14.5, 17.5), (21.0, 24.0)]) {
      canvas.drawLine(Offset(20, from), Offset(20, to), stroke);
    }
  }

  @override
  bool shouldRepaint(_TicketPainter old) =>
      old.color != color || old.cut != cut;
}
