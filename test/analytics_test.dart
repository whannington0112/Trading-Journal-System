import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/trade.dart';
import 'package:my_first_app/utils/analytics.dart';

Trade _t(
  double profit,
  int day, {
  String strategy = '',
  bool plan = true,
  List<String> mistakes = const [],
  double? stop = 1.0950,
  double commission = 0,
}) =>
    Trade(
      id: '$day-$profit',
      symbol: 'EURUSD',
      direction: TradeDirection.buy,
      entryPrice: 1.1000,
      exitPrice: 1.1100,
      stopLoss: stop,
      lotSize: 1,
      pipSize: 0.0001,
      pipValue: 10,
      profit: profit,
      commission: commission,
      openedAt: DateTime(2026, 1, day, 9),
      closedAt: DateTime(2026, 1, day, 12),
      strategy: strategy,
      followedPlan: plan,
      mistakes: mistakes,
    );

void main() {
  test('equity curve and drawdown', () {
    final a = Analytics.from(
      [_t(100, 1), _t(-300, 2), _t(50, 3)],
      startingBalance: 1000,
    );
    expect(a.endingBalance, closeTo(850, 1e-9));
    expect(a.netProfit, closeTo(-150, 1e-9));
    expect(a.maxDrawdown, closeTo(300, 1e-9));
    expect(a.maxDrawdownPct, closeTo(300 / 1100 * 100, 1e-6));
    expect(a.currentDrawdownPct, closeTo(250 / 1100 * 100, 1e-6));
    expect(a.returnPct, closeTo(-15, 1e-9));
  });

  test('streaks', () {
    final a = Analytics.from(
      [_t(10, 1), _t(10, 2), _t(-5, 3), _t(-5, 4), _t(-5, 5), _t(10, 6)],
      startingBalance: 1000,
    );
    expect(a.bestStreak, 2);
    expect(a.worstStreak, 3);
    expect(a.currentStreak, 1);
  });

  test('core ratios', () {
    final a = Analytics.from(
      [_t(40, 1), _t(-20, 2), _t(10, 3)],
      startingBalance: 1000,
    );
    expect(a.winRate, closeTo(66.667, 0.001));
    expect(a.profitFactor, closeTo(2.5, 1e-9));
    expect(a.expectancy, closeTo(10, 1e-9));
    expect(a.payoff, closeTo(25 / 20, 1e-9));
  });

  test('breakdown by strategy', () {
    final a = Analytics.from(
      [
        _t(100, 1, strategy: 'Breakout'),
        _t(-50, 2, strategy: 'Breakout'),
        _t(30, 3, strategy: 'Reversal'),
      ],
      startingBalance: 1000,
    );
    final rows = a.breakdown((t) => t.strategy);
    expect(rows.first.name, 'Breakout');
    expect(rows.first.net, closeTo(50, 1e-9));
    expect(rows.first.winRate, closeTo(50, 1e-9));
  });

  test('discipline score', () {
    expect(disciplineOf(_t(10, 1)), 100);
    expect(disciplineOf(_t(10, 1, plan: false)), 60);
    expect(disciplineOf(_t(10, 1, stop: null)), 70);
    expect(disciplineOf(_t(10, 1, mistakes: ['FOMO'])), 70);
    final a = Analytics.from(
      [_t(10, 1), _t(10, 2, plan: false)],
      startingBalance: 1000,
    );
    expect(a.discipline, closeTo(80, 1e-9));
  });

  test('mistakes are ranked by what they cost', () {
    final a = Analytics.from(
      [
        _t(-100, 1, mistakes: ['FOMO']),
        _t(-20, 2, mistakes: ['Entered early']),
        _t(50, 3),
      ],
      startingBalance: 1000,
    );
    final rows = a.mistakeBreakdown();
    expect(rows.first.name, 'FOMO');
    expect(rows.first.net, closeTo(-100, 1e-9));
  });

  test('commission is part of the risk', () {
    // 50 pips x 10 x 1 lot = 500, plus 7 commission
    expect(_t(100, 1, commission: 7).riskAmount, closeTo(507, 0.01));
  });

  test('sessions by UTC hour', () {
    expect(sessionOf(DateTime.utc(2026, 1, 5, 3)), 'Asian');
    expect(sessionOf(DateTime.utc(2026, 1, 5, 9)), 'London');
    expect(sessionOf(DateTime.utc(2026, 1, 5, 13)), 'London/NY');
    expect(sessionOf(DateTime.utc(2026, 1, 5, 18)), 'New York');
  });

  test('open trades are ignored', () {
    final open = Trade(
      id: 'o',
      symbol: 'EURUSD',
      direction: TradeDirection.buy,
      entryPrice: 1.1,
      lotSize: 1,
      pipSize: 0.0001,
      pipValue: 10,
      openedAt: DateTime(2026, 1, 9),
    );
    final a = Analytics.from([open, _t(10, 1)], startingBalance: 1000);
    expect(a.count, 1);
  });

  test('daily bars fill empty days with zero', () {
    final a = Analytics.from([_t(25, 5)], startingBalance: 1000);
    final bars = a.dailyBars(DateTime(2026, 1, 7), days: 4); // Jan 4..7
    expect(bars, [0.0, 25.0, 0.0, 0.0]);
  });
}