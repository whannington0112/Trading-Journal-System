import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_first_app/data/trade_repository.dart';
import 'package:my_first_app/data/trade_store.dart';
import 'package:my_first_app/main.dart';
import 'package:my_first_app/models/instrument.dart';
import 'package:my_first_app/models/trade.dart';
import 'package:my_first_app/screens/home_shell.dart';
import 'package:my_first_app/utils/formatters.dart';
import 'package:my_first_app/utils/risk_engine.dart';
import 'package:my_first_app/utils/trade_stats.dart';
import 'package:my_first_app/utils/trading_math.dart';
import 'package:my_first_app/utils/validators.dart';

Trade _trade(double profit, {double? stop, String id = 'a'}) => Trade(
  id: id,
  symbol: 'EURUSD',
  direction: TradeDirection.buy,
  entryPrice: 1.1000,
  exitPrice: 1.1100,
  stopLoss: stop,
  lotSize: 1,
  pipSize: 0.0001,
  pipValue: 10,
  profit: profit,
  openedAt: DateTime(2026, 1, 1),
  closedAt: DateTime(2026, 1, 2),
);

class _FailingRepo extends InMemoryTradeRepository {
  @override
  Future<void> upsert(String accountId, Trade trade) async =>
      throw Exception('offline');
}

TradeStore _store([TradeRepository? repo]) => TradeStore(
  repository: repo ?? InMemoryTradeRepository(),
  accountId: 'test',
);

Widget _app(TradeStore store) => TradeJournalApp(home: HomeShell(store: store));

void main() {
  group('screens', () {
    testWidgets('starts empty, nothing hardcoded', (tester) async {
      await tester.pumpWidget(_app(_store()));
      expect(find.text('EURUSD'), findsNothing);
      await tester.tap(find.text('Journal'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No trades yet'), findsOneWidget);
    });

    testWidgets('opens the add trade form', (tester) async {
      await tester.pumpWidget(_app(_store()));
      await tester.tap(find.text('Journal'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FloatingActionButton, 'Add trade'));
      await tester.pumpAndSettle();
      expect(find.text('New trade'), findsOneWidget);
    });

    testWidgets('uses bottom navigation with a hidden drawer', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app(_store()));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('More'), findsOneWidget);

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Hangs Trading Journal'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
    });
  });

  group('store', () {
    test('saves and loads through the repository', () async {
      final repo = InMemoryTradeRepository();
      expect(await _store(repo).upsert(_trade(25)), isNull);
      final fresh = _store(repo);
      await fresh.load();
      expect(fresh.trades.single.profit, 25);
    });

    test('undoes a change when saving fails', () async {
      final store = _store(_FailingRepo());
      expect(await store.upsert(_trade(10)), isNotNull);
      expect(store.trades, isEmpty);
    });
  });

  group('pip value', () {
    final eurusd = Instrument.bySymbol('EURUSD')!;
    final usdjpy = Instrument.bySymbol('USDJPY')!;
    final eurgbp = Instrument.bySymbol('EURGBP')!;
    final gold = Instrument.bySymbol('XAUUSD')!;

    test('quote = account currency is exact', () {
      expect(
        eurusd.pipValue(accountCurrency: 'USD', price: 1.1),
        closeTo(10, 1e-9),
      );
      expect(
        gold.pipValue(accountCurrency: 'USD', price: 2650),
        closeTo(10, 1e-9),
      );
    });

    test('base = account currency depends on price', () {
      expect(
        usdjpy.pipValue(accountCurrency: 'USD', price: 150),
        closeTo(6.6667, 0.001),
      );
    });

    test('cross pair needs a conversion rate', () {
      expect(eurgbp.pipValue(accountCurrency: 'USD', price: 0.85), isNull);
      expect(
        eurgbp.pipValue(
          accountCurrency: 'USD',
          price: 0.85,
          quoteToAccountRate: 1.27,
        ),
        closeTo(12.7, 0.001),
      );
    });

    test('symbol lookup ignores case and slash', () {
      expect(Instrument.bySymbol('eur/usd')?.symbol, 'EURUSD');
    });
  });

  group('risk engine', () {
    test('1% of 10,000 with a 20 pip stop = 0.50 lots', () {
      final p = planPosition(
        riskAmount: 100,
        stopPips: 20,
        pipValue: 10,
        targetPips: 40,
      )!;
      expect(p.lots, closeTo(0.5, 1e-9));
      expect(p.riskAtStop, closeTo(100, 1e-9));
      expect(p.riskReward, closeTo(2, 1e-9));
    });

    test(
      'spread and commission lower the lot size, and risk stays within budget',
      () {
        final p = planPosition(
          riskAmount: 100,
          stopPips: 20,
          pipValue: 10,
          spreadPips: 1,
          commissionPerLot: 7,
        )!;
        expect(p.lossPerLot, closeTo(217, 1e-9));
        expect(p.lots, closeTo(0.46, 1e-9));
        expect(p.riskAtStop, lessThanOrEqualTo(100));
      },
    );

    test('flags when even the minimum lot is too risky', () {
      final p = planPosition(riskAmount: 1, stopPips: 50, pipValue: 10)!;
      expect(p.belowMinLot, isTrue);
      expect(p.minLotRisk, closeTo(5, 1e-9));
    });

    test('check-my-risk mode', () {
      final p = riskForLots(lots: 0.3, stopPips: 25, pipValue: 10)!;
      expect(p.riskAtStop, closeTo(75, 1e-9));
    });

    test('rounds to the broker lot step', () {
      expect(floorToStep(0.2999, 0.01), closeTo(0.29, 1e-9));
      expect(floorToStep(0.29, 0.01), closeTo(0.29, 1e-9));
      expect(floorToStep(1.7, 0.5), closeTo(1.5, 1e-9));
    });

    test('invalid input returns null', () {
      expect(planPosition(riskAmount: 0, stopPips: 20, pipValue: 10), isNull);
    });
  });

  group('number parsing and formatting', () {
    test('thousands separators in money fields', () {
      expect(parseNumber('10,000', amount: true), 10000);
      expect(parseNumber('1,234,567', amount: true), 1234567);
      expect(parseNumber('10,5', amount: true), 10.5);
      expect(parseNumber('1.234,56'), closeTo(1234.56, 1e-9));
    });

    test('decimal comma in prices and lots', () {
      expect(parseNumber('1,0850'), closeTo(1.085, 1e-9));
      expect(parseNumber('0,5'), 0.5);
    });

    test('rejects non-numbers', () {
      expect(parseNumber('NaN'), isNull);
      expect(parseNumber('Infinity'), isNull);
      expect(parseNumber(''), isNull);
      expect(parseNumber('abc'), isNull);
    });

    test('currency formatting', () {
      expect(formatMoney(-17.5), '-\$17.50');
      expect(formatMoney(40), '+\$40.00');
      expect(formatCurrency(1234.5, 'EUR'), '€1,234.50');
      expect(formatMoney(1000, 'UGX'), '+USh 1,000');
      expect(formatMoney(-0.001), '\$0.00');
    });
  });

  group('validators', () {
    test('email', () {
      expect(validateEmail('trader@gmail.com'), isNull);
      expect(validateEmail('bad@@gmail.com'), isNotNull);
      expect(validateEmail('x@test.com'), isNotNull);
      expect(validateEmail('x@mailinator.com'), isNotNull);
      expect(validateEmail('x@gmial.com'), contains('gmail.com'));
    });

    test('password', () {
      expect(validatePassword('short1'), isNotNull);
      expect(validatePassword('onlyletters'), isNotNull);
      expect(validatePassword('Trade2026ok'), isNull);
    });
  });

  group('analytics', () {
    test('R-multiple: 50 pip stop, 1 lot, \$1000 profit = 2R', () {
      final t = _trade(1000, stop: 1.0950);
      expect(t.riskPips, closeTo(50, 0.01));
      expect(t.rMultiple, closeTo(2, 0.01));
    });

    test('no stop loss means no R-multiple', () {
      expect(_trade(100).rMultiple, isNull);
    });

    test('compounding: 1000 at 10% for 2 periods = 1210', () {
      final rows = projectCompounding(
        startBalance: 1000,
        ratePercent: 10,
        periods: 2,
      );
      expect(rows.last.end, closeTo(1210, 0.001));
    });

    test('recovery needed after a 50% drawdown is 100%', () {
      expect(recoveryNeededPercent(50), closeTo(100, 0.001));
    });

    test('stats ignore open trades', () {
      final open = Trade(
        id: 'o',
        symbol: 'EURUSD',
        direction: TradeDirection.buy,
        entryPrice: 1.1,
        lotSize: 1,
        pipSize: 0.0001,
        pipValue: 10,
        openedAt: DateTime(2026, 1, 3),
      );
      final s = TradeStats.from([
        _trade(40, id: '1'),
        _trade(-20, id: '2'),
        _trade(10, id: '3'),
        open,
      ]);
      expect(s.count, 3);
      expect(s.openCount, 1);
      expect(s.netProfit, closeTo(30, 0.001));
      expect(s.profitFactor, closeTo(2.5, 0.001));
    });
  });
}
