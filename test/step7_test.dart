import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/cash_flow.dart';
import 'package:my_first_app/models/trade.dart';
import 'package:my_first_app/utils/analytics.dart';

Trade _closed(double profit, int day) => Trade(
  id: '$day',
  symbol: 'XAUUSD',
  direction: TradeDirection.buy,
  entryPrice: 2000,
  exitPrice: 2001,
  lotSize: 1,
  pipSize: 0.1,
  pipValue: 10,
  profit: profit,
  openedAt: DateTime(2026, 12, day, 9),
  closedAt: DateTime(2026, 12, day, 10),
);

void main() {
  test('withdrawing money does not change drawdown percent', () {
    final a = Analytics.from(
      [_closed(4300000, 1), _closed(-50000, 2), _closed(-172000, 3)],
      startingBalance: 2000000,
      flows: [
        CashFlow(
          id: 'w',
          kind: FlowKind.withdrawal,
          amount: 5100000,
          occurredAt: DateTime(2026, 12, 4),
        ),
      ],
    );
    final expected = 222000 / 6300000 * 100;
    expect(a.maxDrawdownPct, closeTo(expected, 1e-6));
    expect(a.currentDrawdownPct, closeTo(expected, 1e-6));
    expect(a.endingBalance, closeTo(978000, 1e-6));
  });
}
