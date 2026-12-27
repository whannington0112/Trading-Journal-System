import 'dart:math' as math;

class CompoundRow {
  const CompoundRow({
    required this.period,
    required this.start,
    required this.deposit,
    required this.growth,
    required this.end,
  });

  final int period;
  final double start;
  final double deposit;
  final double growth;
  final double end;
}

/// Deposit is added at the start of each period, then the return is applied.
List<CompoundRow> projectCompounding({
  required double startBalance,
  required double ratePercent,
  required int periods,
  double depositPerPeriod = 0,
}) {
  final rows = <CompoundRow>[];
  var balance = startBalance;
  for (var i = 1; i <= periods; i++) {
    final base = balance + depositPerPeriod;
    final growth = base * ratePercent / 100;
    final end = base + growth;
    rows.add(CompoundRow(
      period: i,
      start: balance,
      deposit: depositPerPeriod,
      growth: growth,
      end: end,
    ));
    balance = end;
  }
  return rows;
}

/// Gain needed to get back to break-even after a drawdown of [drawdownPercent].
double recoveryNeededPercent(double drawdownPercent) =>
    drawdownPercent / (100 - math.min(drawdownPercent, 99.99)) * 100;