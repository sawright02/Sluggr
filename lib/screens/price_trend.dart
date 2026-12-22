import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../models/value_history.dart';

/// A small line of how a price has moved. [points] are newest first, and there
/// must be at least two. [label] starts the description for screen readers.
class PriceTrend extends StatelessWidget {
  const PriceTrend({required this.points, required this.label, super.key});

  final List<ValuePoint> points;
  final String label;

  @override
  Widget build(BuildContext context) {
    final oldest = points.last;
    return Semantics(
      label:
          '$label ${formatCents(oldest.cents)} on '
          '${formatDate(oldest.date)}',
      child: CustomPaint(
        size: const Size(120, 48),
        painter: _TrendPainter(
          points: points,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({required this.points, required this.color});

  final List<ValuePoint> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 5.0;
    final start = points.last.date;
    final days = max(1, points.first.date.difference(start).inDays);
    final cents = [for (final point in points) point.cents];
    final low = cents.reduce(min);
    final spread = cents.reduce(max) - low;
    Offset place(ValuePoint point) => Offset(
      inset +
          (size.width - 2 * inset) * point.date.difference(start).inDays / days,
      spread == 0
          ? size.height / 2
          : size.height -
                inset -
                (size.height - 2 * inset) * (point.cents - low) / spread,
    );
    canvas.drawPath(
      Path()..addPolygon([for (final point in points) place(point)], false),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(place(points.first), 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.points != points || old.color != color;
}
