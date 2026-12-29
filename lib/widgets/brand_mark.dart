import 'package:material_ui/material_ui.dart';

import '../brand/brand.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40, this.plain = false});

  final double size;

  /// Candles only, with no background tile (for use on colored surfaces).
  final bool plain;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _MarkPainter(plain)),
      );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.plain);

  final bool plain;

  static const _white = Color(0xFFFFFFFF);
  static const _gold = Color(0xFFFBBF24);

  // center x, wick top, wick bottom, body top, body bottom, color
  static const _candles = <(double, double, double, double, double, Color)>[
    (0.28, 0.36, 0.76, 0.48, 0.68, _white),
    (0.50, 0.28, 0.72, 0.38, 0.60, _white),
    (0.72, 0.18, 0.66, 0.24, 0.50, _gold),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    if (!plain) {
      final rect = Offset.zero & size;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(s * 0.24)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF14B88F), Color(0xFF0A5C5A), Color(0xFF0B1B2E)],
            stops: [0, 0.55, 1],
          ).createShader(rect),
      );
    }
    final scale = plain ? 1.0 : 0.92;
    double p(double f) => s * (0.5 + (f - 0.5) * scale);

    for (final c in _candles) {
      final x = p(c.$1);
      final wickW = s * 0.035 * scale;
      canvas.drawRRect(
        RRect.fromLTRBR(x - wickW / 2, p(c.$2), x + wickW / 2, p(c.$3), Radius.circular(wickW / 2)),
        Paint()..color = c.$6.withValues(alpha: 0.92),
      );
      final bodyW = s * 0.13 * scale;
      canvas.drawRRect(
        RRect.fromLTRBR(x - bodyW / 2, p(c.$4), x + bodyW / 2, p(c.$5), Radius.circular(s * 0.03 * scale)),
        Paint()..color = c.$6,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.plain != plain;
}

/// Logo + name, side by side.
class BrandLockup extends StatelessWidget {
  const BrandLockup({super.key, this.size = 38, this.onDark = false, this.showName = true});

  final double size;
  final bool onDark;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: size),
        if (showName) ...[
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              Brand.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.15,
                color: onDark ? Colors.white : null,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Full-screen loading state with the logo.
class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(size: 76),
              SizedBox(height: 28),
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            ],
          ),
        ),
      );
}