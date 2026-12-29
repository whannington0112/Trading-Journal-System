import '../models/cash_flow.dart';
import '../models/risk_limits.dart';
import '../models/trade.dart';
import 'analytics.dart';
import 'formatters.dart';

enum GuardStatus { ok, warning, breached }

class GuardCheck {
  const GuardCheck({
    required this.id,
    required this.title,
    required this.detail,
    required this.status,
  });

  final String id;
  final String title;
  final String detail;
  final GuardStatus status;
}

class GuardrailReport {
  const GuardrailReport(this.checks);

  final List<GuardCheck> checks;

  List<GuardCheck> get alerts => [
        for (final c in checks)
          if (c.status != GuardStatus.ok) c,
      ];
  bool get hasBreach => checks.any((c) => c.status == GuardStatus.breached);
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Warning from 80% of the limit, breached at 100%.
GuardStatus _level(double value, double limit) => value >= limit
    ? GuardStatus.breached
    : (value >= limit * 0.8 ? GuardStatus.warning : GuardStatus.ok);

/// Checks today's activity against the limits you set. Only closed trades
/// count toward losses, because the app has no live prices.
GuardrailReport evaluateGuardrails({
  required RiskLimits limits,
  required List<Trade> trades,
  required List<CashFlow> flows,
  required double startingBalance,
  required DateTime now,
  required String currency,
}) {
  final checks = <GuardCheck>[];
  if (limits.isEmpty) return const GuardrailReport([]);

  final closed = trades.where((t) => t.isClosed).toList();
  final todayPnl = closed
      .where((t) => _sameDay(t.date, now))
      .fold<double>(0, (s, t) => s + (t.profit ?? 0));
  final todayFlows = flows
      .where((f) => _sameDay(f.occurredAt, now))
      .fold<double>(0, (s, f) => s + f.signed);
  final balanceNow = startingBalance +
      flows.fold<double>(0, (s, f) => s + f.signed) +
      closed.fold<double>(0, (s, t) => s + (t.profit ?? 0));
  final dayStart = balanceNow - todayPnl - todayFlows;

  final dl = limits.dailyLossPct;
  if (dl != null && dayStart > 0) {
    final lossPct = todayPnl < 0 ? -todayPnl / dayStart * 100 : 0.0;
    final status = _level(lossPct, dl);
    checks.add(GuardCheck(
      id: 'daily',
      title: status == GuardStatus.breached
          ? 'Daily loss limit reached'
          : 'Close to your daily loss limit',
      detail: 'Today ${formatMoney(todayPnl, currency)}, which is '
          '${lossPct.toStringAsFixed(1)}% of your balance. '
          'Your limit is ${formatNumber(dl, maxDecimals: 2)}%.',
      status: status,
    ));
  }

  final mt = limits.maxTradesPerDay;
  if (mt != null) {
    final n = trades.where((t) => _sameDay(t.openedAt, now)).length;
    final status = n >= mt
        ? GuardStatus.breached
        : (mt > 2 && n == mt - 1 ? GuardStatus.warning : GuardStatus.ok);
    checks.add(GuardCheck(
      id: 'trades',
      title: status == GuardStatus.breached
          ? 'Daily trade limit reached'
          : 'One trade left today',
      detail: 'You have opened $n trade${n == 1 ? '' : 's'} today. Your limit is $mt.',
      status: status,
    ));
  }

  final md = limits.maxDrawdownPct;
  if (md != null) {
    final dd = Analytics.from(closed, startingBalance: startingBalance, flows: flows)
        .currentDrawdownPct;
    final status = _level(dd, md);
    checks.add(GuardCheck(
      id: 'drawdown',
      title: status == GuardStatus.breached
          ? 'Drawdown limit reached'
          : 'Close to your drawdown limit',
      detail: 'You are ${dd.toStringAsFixed(1)}% below your equity peak. '
          'Your limit is ${formatNumber(md, maxDecimals: 2)}%.',
      status: status,
    ));
  }

  return GuardrailReport(checks);
}