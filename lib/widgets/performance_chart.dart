import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/trade.dart';
import '../utils/formatters.dart';
import 'app_card.dart';

class PerformanceChart extends StatelessWidget {
  const PerformanceChart({
    super.key,
    required this.trades,
    required this.currency,
  });

  final List<Trade> trades;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final closed =
        trades.where((trade) => trade.isClosed && trade.profit != null).toList()
          ..sort((a, b) => a.date.compareTo(b.date));

    final points = <double>[0];
    var cumulative = 0.0;
    for (final trade in closed) {
      cumulative += trade.profit!;
      points.add(cumulative);
    }

    final theme = Theme.of(context);
    return AppCard(
      title: 'Cumulative performance',
      trailing: Text(
        '${closed.length} closed',
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      child: SizedBox(
        height: 240,
        child: CustomPaint(
          painter: _PerformancePainter(
            values: points,
            currency: currency,
            lineColor: theme.colorScheme.primary,
            gridColor: theme.colorScheme.outlineVariant,
            textColor: theme.colorScheme.onSurfaceVariant,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _PerformancePainter extends CustomPainter {
  const _PerformancePainter({
    required this.values,
    required this.currency,
    required this.lineColor,
    required this.gridColor,
    required this.textColor,
  });

  final List<double> values;
  final String currency;
  final Color lineColor;
  final Color gridColor;
  final Color textColor;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 52.0;
    const right = 12.0;
    const top = 12.0;
    const bottom = 24.0;
    final chart = Rect.fromLTWH(
      left,
      top,
      size.width - left - right,
      size.height - top - bottom,
    );

    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    var range = maxValue - minValue;
    if (range == 0) range = math.max(1, maxValue.abs() * 0.2);
    final lower = minValue - range * 0.12;
    final upper = maxValue + range * 0.12;

    final labelPaint = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i <= 4; i++) {
      final fraction = i / 4;
      final y = chart.bottom - chart.height * fraction;
      canvas.drawLine(
        Offset(chart.left, y),
        Offset(chart.right, y),
        Paint()
          ..color = gridColor
          ..strokeWidth = 1,
      );
      final value = lower + (upper - lower) * fraction;
      labelPaint
        ..text = TextSpan(
          text: formatAmount(value, decimals: 0),
          style: TextStyle(color: textColor, fontSize: 10),
        )
        ..layout(maxWidth: left - 8);
      labelPaint.paint(canvas, Offset(0, y - labelPaint.height / 2));
    }

    double xFor(int i) => values.length == 1
        ? chart.left
        : chart.left + chart.width * i / (values.length - 1);
    double yFor(double value) =>
        chart.bottom - chart.height * (value - lower) / (upper - lower);

    final linePath = Path()..moveTo(xFor(0), yFor(values.first));
    for (var i = 1; i < values.length; i++) {
      linePath.lineTo(xFor(i), yFor(values[i]));
    }

    final fillPath = Path.from(linePath)
      ..lineTo(xFor(values.length - 1), chart.bottom)
      ..lineTo(xFor(0), chart.bottom)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.28),
            lineColor.withValues(alpha: 0.02),
          ],
        ).createShader(chart),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final last = Offset(xFor(values.length - 1), yFor(values.last));
    canvas.drawCircle(
      last,
      5,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      last,
      2,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );

    final xLabel = TextPainter(
      text: TextSpan(
        text: '$currency · oldest to newest',
        style: TextStyle(color: textColor, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    xLabel.paint(
      canvas,
      Offset(chart.right - xLabel.width, size.height - xLabel.height),
    );
  }

  @override
  bool shouldRepaint(covariant _PerformancePainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.currency != currency ||
      oldDelegate.lineColor != lineColor;
}

class WinLossBreakdown extends StatelessWidget {
  const WinLossBreakdown({
    super.key,
    required this.wins,
    required this.losses,
    required this.breakEven,
  });

  final int wins;
  final int losses;
  final int breakEven;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = wins + losses + breakEven;
    final winRate = total == 0 ? 0.0 : wins / total * 100;

    return AppCard(
      title: 'Win / loss breakdown',
      child: Row(
        children: [
          SizedBox(
            width: 132,
            height: 132,
            child: CustomPaint(
              painter: _DonutPainter(
                wins: wins,
                losses: losses,
                breakEven: breakEven,
                winColor: const Color(0xFF16A34A),
                lossColor: const Color(0xFFDC2626),
                neutralColor: theme.colorScheme.outlineVariant,
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${winRate.toStringAsFixed(1)}%',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'win rate',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                _Legend(
                  color: const Color(0xFF16A34A),
                  label: 'Wins',
                  value: wins,
                ),
                _Legend(
                  color: const Color(0xFFDC2626),
                  label: 'Losses',
                  value: losses,
                ),
                _Legend(
                  color: theme.colorScheme.outline,
                  label: 'Break-even',
                  value: breakEven,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Text('$value', style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.wins,
    required this.losses,
    required this.breakEven,
    required this.winColor,
    required this.lossColor,
    required this.neutralColor,
  });

  final int wins;
  final int losses;
  final int breakEven;
  final Color winColor;
  final Color lossColor;
  final Color neutralColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = wins + losses + breakEven;
    final rect = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.butt;
    if (total == 0) {
      paint.color = neutralColor;
      canvas.drawArc(rect, 0, math.pi * 2, false, paint);
      return;
    }

    var start = -math.pi / 2;
    for (final item in [
      (wins, winColor),
      (losses, lossColor),
      (breakEven, neutralColor),
    ]) {
      final sweep = item.$1 / total * math.pi * 2;
      if (sweep > 0) {
        paint.color = item.$2;
        canvas.drawArc(rect, start, sweep, false, paint);
        start += sweep;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.wins != wins ||
      oldDelegate.losses != losses ||
      oldDelegate.breakEven != breakEven;
}
