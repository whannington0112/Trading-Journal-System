import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/cash_flow.dart';
import 'package:my_first_app/models/instrument.dart';
import 'package:my_first_app/models/trade.dart';
import 'package:my_first_app/utils/analytics.dart';

Trade _eur({
  double? exit,
  double? profit,
  DateTime? closedAt,
  double commission = 0,
  TradeDirection dir = TradeDirection.buy,
  double entry = 1.1000,
}) => Trade(
  id: 'x',
  symbol: 'EURUSD',
  direction: dir,
  entryPrice: entry,
  exitPrice: exit,
  profit: profit,
  closedAt: closedAt,
  lotSize: 1,
  pipSize: 0.0001,
  pipValue: 10,
  commission: commission,
  openedAt: DateTime(2026, 1, 1),
);

void main() {
  group('instrument lookup', () {
    test('aliases resolve to the right instrument', () {
      expect(Instrument.bySymbol('gold')?.symbol, 'XAUUSD');
      expect(Instrument.bySymbol('NAS100')?.symbol, 'US100');
      expect(Instrument.bySymbol('wti')?.symbol, 'USOIL');
      expect(Instrument.bySymbol('GER40')?.symbol, 'DE40');
      expect(Instrument.bySymbol('TNX')?.symbol, 'US10Y');
      expect(Instrument.bySymbol('eur/usd')?.symbol, 'EURUSD');
    });

    test('broker suffixes are ignored', () {
      expect(Instrument.bySymbol('EURUSD.m')?.symbol, 'EURUSD');
      expect(Instrument.bySymbol('XAUUSDc')?.symbol, 'XAUUSD');
      expect(Instrument.bySymbol('US30.cash')?.symbol, 'US30');
    });

    test('unknown symbols return null', () {
      expect(Instrument.bySymbol('NOTREAL'), isNull);
      expect(Instrument.bySymbol(''), isNull);
    });

    test('search finds by name and category', () {
      final oil = Instrument.search('oil').map((i) => i.symbol);
      expect(oil, containsAll(['USOIL', 'UKOIL']));
      expect(
        Instrument.search('yield').map((i) => i.symbol),
        contains('US10Y'),
      );
      expect(
        Instrument.search('pound').map((i) => i.symbol),
        contains('GBPUSD'),
      );
      expect(Instrument.search('').length, greaterThan(50));
    });

    test('catalog covers every asset class', () {
      for (final c in AssetClass.values) {
        expect(Instrument.defaults.any((i) => i.assetClass == c), isTrue);
      }
    });
  });

  group('pip value', () {
    test('USD account', () {
      double? pv(String s, {double price = 1, double? rate}) =>
          Instrument.bySymbol(s)!.pipValue(
            accountCurrency: 'USD',
            price: price,
            quoteToAccountRate: rate,
          );
      expect(pv('EURUSD'), closeTo(10, 1e-9));
      expect(pv('XAUUSD'), closeTo(10, 1e-9));
      expect(pv('XAGUSD'), closeTo(50, 1e-9));
      expect(pv('USOIL'), closeTo(10, 1e-9));
      expect(pv('US30'), closeTo(1, 1e-9));
      expect(pv('US10Y'), closeTo(10, 1e-9));
      expect(pv('USDJPY', price: 150), closeTo(6.6667, 0.001));
      expect(pv('UK100'), isNull);
      expect(pv('UK100', rate: 1.27), closeTo(1.27, 1e-9));
    });

    test('EUR account needs a rate for dollar-quoted instruments', () {
      final gold = Instrument.bySymbol('XAUUSD')!;
      expect(gold.pipValue(accountCurrency: 'EUR', price: 2000), isNull);
      expect(
        gold.pipValue(
          accountCurrency: 'EUR',
          price: 2000,
          quoteToAccountRate: 0.92,
        ),
        closeTo(9.2, 1e-9),
      );
    });
  });

  group('closing trades', () {
    test('estimate net: 50 pips, 1 lot, 7 commission', () {
      expect(_eur(commission: 7).estimateNet(1.1050), closeTo(493, 0.01));
    });

    test('estimate net for a sell', () {
      expect(
        _eur(dir: TradeDirection.sell).estimateNet(1.0950),
        closeTo(500, 0.01),
      );
    });

    test('break-even costs only the commission', () {
      expect(_eur(commission: 7).estimateNet(1.1000), closeTo(-7, 1e-9));
    });

    test('copyWith closes and reopens', () {
      final open = _eur();
      expect(open.isClosed, isFalse);
      final closed = open.copyWith(
        exitPrice: 1.105,
        profit: 493.0,
        closedAt: DateTime(2026, 1, 2),
      );
      expect(closed.isClosed, isTrue);
      expect(closed.profit, 493);
      final reopened = closed.copyWith(
        exitPrice: null,
        profit: null,
        closedAt: null,
      );
      expect(reopened.isClosed, isFalse);
      expect(reopened.closedAt, isNull);
    });
  });

  group('balance, deposits and withdrawals', () {
    Trade closed(double profit, int day) =>
        _eur(exit: 1.1, profit: profit, closedAt: DateTime(2026, 1, day, 12));

    CashFlow flow(FlowKind k, double amt, int day) => CashFlow(
      id: '$k$day',
      kind: k,
      amount: amt,
      occurredAt: DateTime(2026, 1, day, 12),
    );

    test('flows move the balance but are not profit', () {
      final a = Analytics.from(
        [closed(100, 2)],
        startingBalance: 1000,
        flows: [
          flow(FlowKind.deposit, 500, 3),
          flow(FlowKind.withdrawal, 200, 4),
        ],
      );
      expect(a.endingBalance, closeTo(1400, 1e-9));
      expect(a.netProfit, closeTo(100, 1e-9));
      expect(a.maxDrawdown, 0);
      expect(a.returnPct, closeTo(100 / 1500 * 100, 1e-6));
    });

    test('a withdrawal does not create or hide drawdown', () {
      final a = Analytics.from(
        [closed(100, 2), closed(-300, 3)],
        startingBalance: 1000,
        flows: [flow(FlowKind.withdrawal, 100, 4)],
      );
      expect(a.maxDrawdown, closeTo(300, 1e-9));
      expect(a.currentDrawdownPct, closeTo(300 / 1100 * 100, 1e-6));
      expect(a.endingBalance, closeTo(700, 1e-9));
    });
  });
}
