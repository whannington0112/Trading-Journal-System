import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class EquityChart extends StatelessWidget {
  const EquityChart({
    super.key,
    required this.values,
    required this.color,
    this.baseline,
    this.height = 220,
  });

  final List<double> values;
  final Color color;
  final double? baseline;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _LinePainter(values, color, baseline, Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.10)),
        ),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, this.color, this.baseline, this.grid);

  final List<double> values;
  final Color color;
  final double? baseline;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    var minV = values.reduce(math.min);
    var maxV = values.reduce(math.max);
    final base = baseline;
    if (base != null) {
      minV = math.min(minV, base);
      maxV = math.max(maxV, base);
    }
    if (maxV == minV) {
      maxV += 1;
      minV -= 1;
    }
    final pad = (maxV - minV) * 0.1;
    minV -= pad;
    maxV += pad;

    double x(int i) => i / (values.length - 1) * size.width;
    double y(double v) => size.height - (v - minV) / (maxV - minV) * size.height;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final gy = size.height * i / 3;
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), gridPaint);
    }

    final line = Path()..moveTo(x(0), y(values[0]));
    for (var i = 1; i < values.length; i++) {
      line.lineTo(x(i), y(values[i]));
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    if (base != null) {
      canvas.drawLine(
        Offset(0, y(base)),
        Offset(size.width, y(base)),
        Paint()
          ..color = color.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      );
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.values != values || old.color != color || old.baseline != baseline;
}

class PnlBars extends StatelessWidget {
  const PnlBars({
    super.key,
    required this.values,
    required this.positive,
    required this.negative,
    this.height = 180,
  });

  final List<double> values;
  final Color positive;
  final Color negative;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _BarsPainter(values, positive, negative, Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.10)),
        ),
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.pos, this.neg, this.grid);

  final List<double> values;
  final Color pos;
  final Color neg;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final minV = math.min(0.0, values.reduce(math.min));
    final maxV = math.max(0.0, values.reduce(math.max));
    final span = (maxV - minV) == 0 ? 1.0 : (maxV - minV);
    double y(double v) => size.height - (v - minV) / span * size.height;

    final zeroY = y(0);
    canvas.drawLine(
      Offset(0, zeroY),
      Offset(size.width, zeroY),
      Paint()
        ..color = grid
        ..strokeWidth = 1,
    );

    final slot = size.width / values.length;
    final barW = math.max(2.0, slot * 0.64);
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == 0) continue;
      final left = i * slot + (slot - barW) / 2;
      final yv = y(v);
      final rect = Rect.fromLTRB(
        left,
        math.min(zeroY, yv),
        left + barW,
        math.max(zeroY, yv) + (v == 0 ? 1 : 0),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        Paint()..color = v > 0 ? pos : neg,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.values != values || old.pos != pos || old.neg != neg;
}

class RingGauge extends StatelessWidget {
  const RingGauge({
    super.key,
    required this.value,
    required this.color,
    this.size = 120,
    this.strokeWidth = 12,
    this.child,
  });

  /// 0 to 1.
  final double value;
  final Color color;
  final double size;
  final double strokeWidth;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
            value.clamp(0.0, 1.0).toDouble(),
            color,
            Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.10),
            strokeWidth,
          ),
          child: Center(child: child),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track, this.stroke);

  final double value;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * value,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.stroke != stroke;
}