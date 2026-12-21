import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../models/asking_price.dart';

/// A small line of how a card's asking price has moved. [prices] are newest
/// first, and there must be at least two.
class PriceTrend extends StatelessWidget {
  const PriceTrend({required this.prices, super.key});

  final List<AskingPrice> prices;

  @override
  Widget build(BuildContext context) {
    final oldest = prices.last;
    return Semantics(
      label:
          'Asking price was ${formatCents(oldest.priceCents)} on '
          '${formatDate(oldest.date)}',
      child: CustomPaint(
        size: const Size(120, 48),
        painter: _TrendPainter(
          prices: prices,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({required this.prices, required this.color});

  final List<AskingPrice> prices;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 5.0;
    final start = prices.last.date;
    final days = max(1, prices.first.date.difference(start).inDays);
    final cents = [for (final price in prices) price.priceCents];
    final low = cents.reduce(min);
    final spread = cents.reduce(max) - low;
    Offset point(AskingPrice price) => Offset(
      inset +
          (size.width - 2 * inset) * price.date.difference(start).inDays / days,
      spread == 0
          ? size.height / 2
          : size.height -
                inset -
                (size.height - 2 * inset) * (price.priceCents - low) / spread,
    );
    canvas.drawPath(
      Path()..addPolygon([for (final p in prices) point(p)], false),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(point(prices.first), 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.prices != prices || old.color != color;
}
