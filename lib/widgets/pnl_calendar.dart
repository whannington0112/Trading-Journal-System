import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class PnlCalendar extends StatefulWidget {
  const PnlCalendar({super.key, required this.daily, required this.currency});

  final Map<DateTime, double> daily;
  final String currency;

  @override
  State<PnlCalendar> createState() => _PnlCalendarState();
}

class _PnlCalendarState extends State<PnlCalendar> {
  late DateTime _month = _initial();

  DateTime _initial() {
    if (widget.daily.isEmpty) {
      final n = DateTime.now();
      return DateTime(n.year, n.month);
    }
    final last = widget.daily.keys.reduce((a, b) => a.isAfter(b) ? a : b);
    return DateTime(last.year, last.month);
  }

  @override
  void didUpdateWidget(PnlCalendar old) {
    super.didUpdateWidget(old);
    if (!mapEquals(old.daily, widget.daily)) _month = _initial();
  }

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = DateTime(_month.year, _month.month, 1).weekday - 1;
    final today = DateTime.now();

    var maxAbs = 0.0;
    var total = 0.0;
    var tradingDays = 0;
    for (var d = 1; d <= daysInMonth; d++) {
      final v = widget.daily[DateTime(_month.year, _month.month, d)];
      if (v != null) {
        total += v;
        tradingDays++;
        if (v.abs() > maxAbs) maxAbs = v.abs();
      }
    }

    Widget cell(int day) {
      final v = widget.daily[DateTime(_month.year, _month.month, day)];
      final isToday = today.year == _month.year &&
          today.month == _month.month &&
          today.day == day;
      Color? fill;
      if (v != null && maxAbs > 0) {
        final base = v >= 0 ? AppTheme.profit : AppTheme.loss;
        fill = base.withValues(alpha: 0.15 + 0.5 * (v.abs() / maxAbs));
      }
      return Container(
        decoration: BoxDecoration(
          color: fill ?? theme.colorScheme.onSurface.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(8),
          border: isToday
              ? Border.all(color: theme.colorScheme.primary, width: 1.5)
              : null,
        ),
        padding: const EdgeInsets.all(2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$day', style: TextStyle(fontSize: 11, color: muted)),
            if (v != null)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatCompact(v),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => _shift(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${monthNames[_month.month - 1]} ${_month.year}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall,
              ),
            ),
            IconButton(
              onPressed: () => _shift(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final d in weekdayNames)
              Expanded(
                child: Center(
                  child: Text(d.substring(0, 1), style: TextStyle(color: muted, fontSize: 12)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= daysInMonth; d++) cell(d),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          tradingDays == 0
              ? 'No closed trades this month'
              : 'Month: ${formatMoney(total, widget.currency)} · $tradingDays trading day${tradingDays == 1 ? '' : 's'}',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: tradingDays == 0
                ? muted
                : (total >= 0 ? AppTheme.profit : AppTheme.loss),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}