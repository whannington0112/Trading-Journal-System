import '../models/cash_flow.dart';
import '../models/trade.dart';
import 'formatters.dart';

const sessionNames = ['Asian', 'London', 'London/NY', 'New York'];

/// Approximate market session from the open time (UTC hours, ignoring
/// daylight saving).
String sessionOf(DateTime t) {
  final h = t.toUtc().hour;
  if (h >= 7 && h < 12) return 'London';
  if (h >= 12 && h < 16) return 'London/NY';
  if (h >= 16 && h < 21) return 'New York';
  return 'Asian';
}

/// 0 to 100 per trade: 40 followed the plan, 30 had a stop loss,
/// 30 no execution mistakes tagged.
double disciplineOf(Trade t) {
  var s = 0.0;
  s += 40 * t.planAdherence;
  if (t.stopLoss != null) s += 30;
  if (t.mistakes.isEmpty) s += 30;
  return s;
}

class EquityPoint {
  const EquityPoint(this.date, this.balance);
  final DateTime date;
  final double balance;
}

class BreakdownRow {
  const BreakdownRow({
    required this.name,
    required this.count,
    required this.wins,
    required this.grossProfit,
    required this.grossLoss,
    required this.totalR,
    required this.rCount,
  });

  final String name;
  final int count;
  final int wins;
  final double grossProfit;
  final double grossLoss; // positive number
  final double totalR;
  final int rCount;

  double get net => grossProfit - grossLoss;
  double get winRate => count == 0 ? 0 : wins / count * 100;
  double? get avgR => rCount == 0 ? null : totalR / rCount;
  double? get profitFactor => grossLoss == 0 ? null : grossProfit / grossLoss;
}

class RuleImpactRow {
  const RuleImpactRow({
    required this.label,
    required this.followed,
    required this.broken,
  });
  final String label;
  final BreakdownRow followed;
  final BreakdownRow broken;
}

class Analytics {
  Analytics._({
    required this.closed,
    required this.startingBalance,
    required this.endingBalance,
    required this.deposits,
    required this.withdrawals,
    required this.wins,
    required this.losses,
    required this.breakeven,
    required this.grossProfit,
    required this.grossLoss,
    required this.largestWin,
    required this.largestLoss,
    required this.totalR,
    required this.rCount,
    required this.bestStreak,
    required this.worstStreak,
    required this.currentStreak,
    required this.maxDrawdown,
    required this.maxDrawdownPct,
    required this.currentDrawdownPct,
    required this.equity,
    required this.daily,
    required this.avgHoldMinutes,
    required this.planRate,
    required this.stopRate,
    required this.cleanRate,
  });

  /// Only closed trades count as performance. [flows] (deposits and
  /// withdrawals inside the period) move the balance but never count as
  /// profit, and they do not create or hide drawdown.
  factory Analytics.from(
    List<Trade> all, {
    required double startingBalance,
    List<CashFlow> flows = const [],
  }) {
    final closed = all.where((t) => t.isClosed).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final events =
        <({DateTime date, Trade? trade, CashFlow? flow})>[
          for (final t in closed) (date: t.date, trade: t, flow: null),
          for (final f in flows) (date: f.occurredAt, trade: null, flow: f),
        ]..sort((a, b) {
          final c = a.date.compareTo(b.date);
          if (c != 0) return c;
          return (a.flow != null ? 0 : 1) - (b.flow != null ? 0 : 1);
        });

    var wins = 0, losses = 0, be = 0, rCount = 0, holdN = 0;
    var stop = 0, clean = 0;
    var planSum = 0.0;
    var gp = 0.0, gl = 0.0, totalR = 0.0, holdMin = 0.0;
    var deposits = 0.0, withdrawals = 0.0;
    double? largestWin, largestLoss;
    var run = 0, bestStreak = 0, worstStreak = 0;
    var balance = startingBalance, peak = startingBalance;
    var maxDd = 0.0, maxDdPct = 0.0;
    final equity = <EquityPoint>[];
    final daily = <DateTime, double>{};

    for (final e in events) {
      final f = e.flow;
      if (f != null) {
        final before = balance;
        balance += f.signed;
        // Scale the peak with the money moved, so drawdown % ignores
        // deposits and withdrawals.
        peak = (before > 0 && balance > 0)
            ? peak * (balance / before)
            : balance;
        if (peak < balance) peak = balance;
        if (f.kind == FlowKind.deposit) {
          deposits += f.amount;
        } else {
          withdrawals += f.amount;
        }
        equity.add(EquityPoint(f.occurredAt, balance));
        continue;
      }

      final t = e.trade!;
      final p = t.profit!;
      if (p > 0) {
        wins++;
        gp += p;
        run = run > 0 ? run + 1 : 1;
        if (run > bestStreak) bestStreak = run;
        if (largestWin == null || p > largestWin) largestWin = p;
      } else if (p < 0) {
        losses++;
        gl += -p;
        run = run < 0 ? run - 1 : -1;
        if (-run > worstStreak) worstStreak = -run;
        if (largestLoss == null || p < largestLoss) largestLoss = p;
      } else {
        be++;
        run = 0;
      }

      final r = t.rMultiple;
      if (r != null) {
        totalR += r;
        rCount++;
      }

      balance += p;
      if (balance > peak) peak = balance;
      final dd = peak - balance;
      if (dd > maxDd) maxDd = dd;
      final ddPct = peak > 0 ? dd / peak * 100 : 0.0;
      if (ddPct > maxDdPct) maxDdPct = ddPct;
      equity.add(EquityPoint(t.date, balance));

      final d = t.date;
      final key = DateTime(d.year, d.month, d.day);
      daily[key] = (daily[key] ?? 0) + p;

      final h = t.holdTime;
      if (h != null && !h.isNegative) {
        holdMin += h.inMinutes;
        holdN++;
      }
      planSum += t.planAdherence;
      if (t.stopLoss != null) stop++;
      if (t.mistakes.isEmpty) clean++;
    }

    final n = closed.length;
    double pct(int x) => n == 0 ? 0 : x / n * 100;
    return Analytics._(
      closed: closed,
      startingBalance: startingBalance,
      endingBalance: balance,
      deposits: deposits,
      withdrawals: withdrawals,
      wins: wins,
      losses: losses,
      breakeven: be,
      grossProfit: gp,
      grossLoss: gl,
      largestWin: largestWin,
      largestLoss: largestLoss,
      totalR: totalR,
      rCount: rCount,
      bestStreak: bestStreak,
      worstStreak: worstStreak,
      currentStreak: run,
      maxDrawdown: maxDd,
      maxDrawdownPct: maxDdPct,
      currentDrawdownPct: peak > 0 ? (peak - balance) / peak * 100 : 0,
      equity: equity,
      daily: daily,
      avgHoldMinutes: holdN == 0 ? null : holdMin / holdN,
      planRate: n == 0 ? 0 : planSum / n * 100,
      stopRate: pct(stop),
      cleanRate: pct(clean),
    );
  }

  final List<Trade> closed; // oldest first
  final double startingBalance; // balance at the start of the period
  final double endingBalance; // includes deposits and withdrawals
  final double deposits;
  final double withdrawals;
  final int wins;
  final int losses;
  final int breakeven;
  final double grossProfit;
  final double grossLoss;
  final double? largestWin;
  final double? largestLoss;
  final double totalR;
  final int rCount;
  final int bestStreak;
  final int worstStreak;
  final int currentStreak; // positive = wins in a row, negative = losses
  final double maxDrawdown;
  final double maxDrawdownPct;
  final double currentDrawdownPct;
  final List<EquityPoint> equity;
  final Map<DateTime, double> daily;
  final double? avgHoldMinutes;
  final double planRate;
  final double stopRate;
  final double cleanRate;

  int get count => closed.length;
  double get netProfit => grossProfit - grossLoss;
  double get winRate => count == 0 ? 0 : wins / count * 100;
  double get avgWin => wins == 0 ? 0 : grossProfit / wins;
  double get avgLoss => losses == 0 ? 0 : grossLoss / losses;
  double get expectancy => count == 0 ? 0 : netProfit / count;
  double? get profitFactor => grossLoss == 0 ? null : grossProfit / grossLoss;
  double? get payoff => avgLoss == 0 ? null : avgWin / avgLoss;
  double? get avgR => rCount == 0 ? null : totalR / rCount;

  /// Net trading profit divided by the capital put to work: the balance at
  /// the start of the period plus deposits made during it.
  double? get returnPct {
    final base = startingBalance + deposits;
    return base > 0 ? netProfit / base * 100 : null;
  }

  double? get discipline =>
      count == 0 ? null : planRate * 0.4 + stopRate * 0.3 + cleanRate * 0.3;

  MapEntry<DateTime, double>? get bestDay {
    MapEntry<DateTime, double>? best;
    for (final e in daily.entries) {
      if (best == null || e.value > best.value) best = e;
    }
    return best;
  }

  MapEntry<DateTime, double>? get worstDay {
    MapEntry<DateTime, double>? worst;
    for (final e in daily.entries) {
      if (worst == null || e.value < worst.value) worst = e;
    }
    return worst;
  }

  List<double> dailyBars(DateTime end, {int days = 30}) => [
    for (var i = days - 1; i >= 0; i--)
      daily[DateTime(end.year, end.month, end.day - i)] ?? 0.0,
  ];

  List<double> weeklyBars(DateTime end, {int weeks = 12}) {
    final weekly = <DateTime, double>{};
    daily.forEach((d, v) {
      final ws = DateTime(d.year, d.month, d.day - (d.weekday - 1));
      weekly[ws] = (weekly[ws] ?? 0) + v;
    });
    final endWs = DateTime(end.year, end.month, end.day - (end.weekday - 1));
    return [
      for (var i = weeks - 1; i >= 0; i--)
        weekly[DateTime(endWs.year, endWs.month, endWs.day - 7 * i)] ?? 0.0,
    ];
  }

  BreakdownRow _row(String name, List<Trade> ts) {
    var wins = 0, rCount = 0;
    var gp = 0.0, gl = 0.0, totalR = 0.0;
    for (final t in ts) {
      final p = t.profit ?? 0;
      if (p > 0) {
        wins++;
        gp += p;
      } else if (p < 0) {
        gl += -p;
      }
      final r = t.rMultiple;
      if (r != null) {
        totalR += r;
        rCount++;
      }
    }
    return BreakdownRow(
      name: name,
      count: ts.length,
      wins: wins,
      grossProfit: gp,
      grossLoss: gl,
      totalR: totalR,
      rCount: rCount,
    );
  }

  List<BreakdownRow> breakdown(
    String Function(Trade) key, {
    int Function(String)? order,
  }) {
    final map = <String, List<Trade>>{};
    for (final t in closed) {
      (map[key(t)] ??= []).add(t);
    }
    final rows = [for (final e in map.entries) _row(e.key, e.value)];
    if (order != null) {
      rows.sort((a, b) => order(a.name).compareTo(order(b.name)));
    } else {
      rows.sort((a, b) => b.net.compareTo(a.net));
    }
    return rows;
  }

  List<BreakdownRow> mistakeBreakdown() {
    final map = <String, List<Trade>>{};
    for (final t in closed) {
      for (final m in t.mistakes) {
        (map[m] ??= []).add(t);
      }
    }
    final rows = [for (final e in map.entries) _row(e.key, e.value)];
    rows.sort((a, b) => a.net.compareTo(b.net));
    return rows;
  }

  /// For each rule: results on trades where you followed it versus broke it.
  /// Rules whose name is unknown ([labelOf] returns null) are left out.
  List<RuleImpactRow> ruleImpact(String? Function(String id) labelOf) {
    final followed = <String, List<Trade>>{};
    final broken = <String, List<Trade>>{};
    for (final t in closed) {
      t.ruleChecks.forEach(
        (id, ok) => ((ok ? followed : broken)[id] ??= []).add(t),
      );
    }
    final rows = <RuleImpactRow>[];
    for (final id in {...followed.keys, ...broken.keys}) {
      final label = labelOf(id);
      if (label == null) continue;
      rows.add(
        RuleImpactRow(
          label: label,
          followed: _row('Followed', followed[id] ?? const []),
          broken: _row('Broken', broken[id] ?? const []),
        ),
      );
    }
    rows.sort(
      (a, b) => a.broken.net.compareTo(b.broken.net),
    ); // costliest to break first
    return rows;
  }
}

String streakLabel(int s) => s == 0
    ? '—'
    : (s > 0
          ? '$s win${s == 1 ? '' : 's'}'
          : '${-s} loss${s == -1 ? '' : 'es'}');

String weekdayOf(Trade t) => weekdayNames[t.date.weekday - 1];
