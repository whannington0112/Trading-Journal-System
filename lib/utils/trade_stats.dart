import '../models/trade.dart';

class TradeStats {
  const TradeStats({
    required this.count,
    required this.openCount,
    required this.wins,
    required this.losses,
    required this.grossProfit,
    required this.grossLoss,
    required this.totalR,
    required this.rCount,
  });

  /// Only closed trades count toward performance. Open trades are tallied
  /// separately.
  factory TradeStats.from(List<Trade> all) {
    var closed = 0, open = 0, wins = 0, losses = 0, rCount = 0;
    var gp = 0.0, gl = 0.0, totalR = 0.0;
    for (final t in all) {
      final p = t.profit;
      if (!t.isClosed || p == null) {
        open++;
        continue;
      }
      closed++;
      if (p > 0) {
        wins++;
        gp += p;
      } else if (p < 0) {
        losses++;
        gl += -p;
      }
      final r = t.rMultiple;
      if (r != null) {
        totalR += r;
        rCount++;
      }
    }
    return TradeStats(
      count: closed,
      openCount: open,
      wins: wins,
      losses: losses,
      grossProfit: gp,
      grossLoss: gl,
      totalR: totalR,
      rCount: rCount,
    );
  }

  final int count; // closed trades
  final int openCount;
  final int wins;
  final int losses;
  final double grossProfit;
  final double grossLoss; // stored as a positive number
  final double totalR;
  final int rCount;

  double get netProfit => grossProfit - grossLoss;
  double get winRate => count == 0 ? 0 : wins / count * 100;
  double get avgWin => wins == 0 ? 0 : grossProfit / wins;
  double get avgLoss => losses == 0 ? 0 : grossLoss / losses;
  double get expectancy => count == 0 ? 0 : netProfit / count;
  double? get profitFactor => grossLoss == 0 ? null : grossProfit / grossLoss;
  double? get avgR => rCount == 0 ? null : totalR / rCount;
}