import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/risk_limits.dart';
import 'package:my_first_app/models/trade.dart';
import 'package:my_first_app/utils/guardrails.dart';

final _now = DateTime(2026, 12, 28, 15);

Trade _closed(double profit, DateTime when) => Trade(
  id: '$profit$when',
  symbol: 'EURUSD',
  direction: TradeDirection.buy,
  entryPrice: 1.1,
  exitPrice: 1.1,
  lotSize: 1,
  pipSize: 0.0001,
  pipValue: 10,
  profit: profit,
  openedAt: when.subtract(const Duration(hours: 1)),
  closedAt: when,
);

Trade _open(DateTime when) => Trade(
  id: 'o$when',
  symbol: 'EURUSD',
  direction: TradeDirection.buy,
  entryPrice: 1.1,
  lotSize: 1,
  pipSize: 0.0001,
  pipValue: 10,
  openedAt: when,
);

GuardrailReport _report(RiskLimits l, List<Trade> t, {double start = 10000}) =>
    evaluateGuardrails(
      limits: l,
      trades: t,
      flows: const [],
      startingBalance: start,
      now: _now,
      currency: 'USD',
    );

void main() {
  const daily = RiskLimits(dailyLossPct: 2);

  test('daily loss: breached, warning, fine', () {
    expect(
      _report(daily, [_closed(-250, _now)]).checks.single.status,
      GuardStatus.breached,
    );
    expect(
      _report(daily, [_closed(-170, _now)]).checks.single.status,
      GuardStatus.warning,
    );
    expect(_report(daily, [_closed(-50, _now)]).alerts, isEmpty);
  });

  test("yesterday's loss does not count today", () {
    final yesterday = DateTime(2026, 12, 27, 12);
    expect(_report(daily, [_closed(-500, yesterday)]).alerts, isEmpty);
  });

  test('profit never trips the daily loss limit', () {
    expect(_report(daily, [_closed(400, _now)]).alerts, isEmpty);
  });

  test('trades per day counts open trades too', () {
    const l = RiskLimits(maxTradesPerDay: 3);
    final two = [_closed(10, _now), _open(_now)];
    expect(_report(l, two).checks.single.status, GuardStatus.warning);
    final three = [...two, _open(_now)];
    expect(_report(l, three).checks.single.status, GuardStatus.breached);
  });

  test('drawdown from peak', () {
    const l = RiskLimits(maxDrawdownPct: 5);
    final t = [
      _closed(1000, DateTime(2026, 12, 20, 12)),
      _closed(-600, DateTime(2026, 12, 21, 12)),
    ];
    expect(
      _report(l, t).checks.single.status,
      GuardStatus.breached,
    ); // 600 / 11,000 = 5.45%
  });

  test('no limits, no checks', () {
    expect(_report(const RiskLimits(), [_closed(-900, _now)]).checks, isEmpty);
  });
}
