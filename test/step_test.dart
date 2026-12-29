import 'package:flutter_test/flutter_test.dart';
import 'package:my_first_app/models/instrument.dart';
import 'package:my_first_app/models/review.dart';
import 'package:my_first_app/models/trade.dart';
import 'package:my_first_app/utils/analytics.dart';
import 'package:my_first_app/utils/csv_codec.dart';
import 'package:my_first_app/utils/trade_export.dart';
import 'package:my_first_app/utils/trade_import.dart';

const _mt4 = '''Ticket,Open Time,Type,Size,Item,Price,S / L,T / P,Close Time,Price,Commission,Swap,Profit
1001,2026.12.18 10:00:00,buy,1.00,eurusd,1.10000,1.09500,1.11000,2026.12.18 14:00:00,1.10500,-7.00,0.00,500.00
1002,2026.12.19 09:00:00,sell,0.50,xauusd,2650.00,2655.00,2640.00,2026.12.19 11:00:00,2640.00,-3.50,-1.00,500.00
1003,2026.12.19 09:00:00,balance,,,,,,,,,,1000.00
1004,2026.12.20 09:00:00,buy,1.00,foobar,1.0,0,0,2026.12.20 10:00:00,1.1,0,0,10.00
''';

Trade _ruled(Map<String, bool> checks, double profit) => Trade(
  id: '$profit${checks.hashCode}',
  symbol: 'EURUSD',
  direction: TradeDirection.buy,
  entryPrice: 1.1,
  exitPrice: 1.1,
  stopLoss: 1.095,
  lotSize: 1,
  pipSize: 0.0001,
  pipValue: 10,
  profit: profit,
  ruleChecks: checks,
  openedAt: DateTime(2026, 1, 5, 9),
  closedAt: DateTime(2026, 1, 5, 10),
);

void main() {
  tearDown(() => Instrument.setCustom(const []));

  group('csv', () {
    test('quotes, commas and doubled quotes', () {
      expect(parseCsv('a,b\n"x,1","he said ""hi"""\n'), [
        ['a', 'b'],
        ['x,1', 'he said "hi"'],
      ]);
    });

    test('semicolons and a BOM', () {
      expect(parseCsv('\uFEFFa;b\n1,5;2\n'), [
        ['a', 'b'],
        ['1,5', '2'],
      ]);
    });

    test('round trip', () {
      final rows = [
        ['a', 'b,c', 'd"e'],
        ['1', '', 'line\nbreak'],
      ];
      expect(parseCsv(toCsv(rows)), rows);
    });
  });

  group('dates', () {
    test('formats', () {
      expect(
        parseImportDate('2026.12.18 10:30:15'),
        DateTime(2026, 12, 18, 10, 30, 15),
      );
      expect(
        parseImportDate('18/12/2026 10:30'),
        DateTime(2026, 12, 18, 10, 30),
      );
      expect(
        parseImportDate('12/18/2026 10:30'),
        DateTime(2026, 12, 18, 10, 30),
      );
      expect(
        parseImportDate('03/04/2026', dayFirst: false),
        DateTime(2026, 3, 4),
      );
      expect(
        parseImportDate('03/04/2026', dayFirst: true),
        DateTime(2026, 4, 3),
      );
      expect(
        parseImportDate('12/18/2026 2:30 PM'),
        DateTime(2026, 12, 18, 14, 30),
      );
      expect(parseImportDate('31/02/2026'), isNull);
      expect(parseImportDate('nonsense'), isNull);
    });
  });

  group('import', () {
    test('MetaTrader-style report', () {
      final r = parseTradesCsv(_mt4, accountCurrency: 'USD', knownIds: {});
      expect(r.usable, isTrue);
      expect(r.trades.length, 2);
      expect(r.skipped, 1);
      expect(r.issues.length, 1);

      final a = r.trades[0];
      expect(a.symbol, 'EURUSD');
      expect(a.profit, closeTo(493, 1e-9));
      expect(a.commission, 7);
      expect(a.stopLoss, closeTo(1.095, 1e-9));
      expect(a.externalId, '1001');
      expect(a.rMultiple, closeTo(493 / 507, 1e-6));

      final b = r.trades[1];
      expect(b.symbol, 'XAUUSD');
      expect(b.direction, TradeDirection.sell);
      expect(b.profit, closeTo(495.5, 1e-9));
      expect(b.pipValue, closeTo(10, 1e-9));
    });

    test('known tickets are skipped', () {
      final r = parseTradesCsv(
        _mt4,
        accountCurrency: 'USD',
        knownIds: {'1001'},
      );
      expect(r.duplicates, 1);
      expect(r.trades.length, 1);
    });

    test('missing columns are reported', () {
      final r = parseTradesCsv(
        'a,b\n1,2\n',
        accountCurrency: 'USD',
        knownIds: {},
      );
      expect(r.usable, isFalse);
      expect(r.missingColumns, contains('symbol'));
    });

    test('pip value is worked out from the trade when it cannot be derived', () {
      const csv =
          'Symbol,Type,Volume,Open Time,Close Time,Open Price,Close Price,Net Profit\n'
          'EURGBP,buy,1,2026-12-18 10:00,2026-12-18 12:00,0.8500,0.8550,635\n';
      final r = parseTradesCsv(csv, accountCurrency: 'USD', knownIds: {});
      expect(r.trades.single.pipValue, closeTo(12.7, 1e-6));
      expect(r.trades.single.profit, 635);
    });

    test('export then import gives the same trade', () {
      final original = Trade(
        id: 'abc',
        symbol: 'EURUSD',
        direction: TradeDirection.buy,
        entryPrice: 1.1,
        exitPrice: 1.105,
        stopLoss: 1.095,
        takeProfit: 1.11,
        lotSize: 1,
        pipSize: 0.0001,
        pipValue: 10,
        profit: 493,
        commission: 7,
        strategy: '=SUM(A1)',
        notes: 'Waited for the retest, then entered.',
        openedAt: DateTime(2026, 12, 18, 10),
        closedAt: DateTime(2026, 12, 18, 14),
      );
      final csv = tradesToCsv([original]);
      expect(csv.contains("'=SUM(A1)"), isTrue); // formulas are neutralised
      final r = parseTradesCsv(csv, accountCurrency: 'USD', knownIds: {});
      final t = r.trades.single;
      expect(t.symbol, 'EURUSD');
      expect(t.profit, 493);
      expect(t.commission, 7);
      expect(t.stopLoss, closeTo(1.095, 1e-9));
      expect(t.strategy, '=SUM(A1)');
      expect(t.notes, 'Waited for the retest, then entered.');
      expect(t.externalId, 'abc');
    });
  });

  group('rules', () {
    test('plan adherence', () {
      expect(_ruled({'a': true, 'b': false}, 10).planAdherence, 0.5);
      expect(_ruled({'a': true, 'b': true}, 10).planAdherence, 1.0);
    });

    test('discipline uses the share of rules followed', () {
      expect(
        disciplineOf(_ruled({'a': true, 'b': false}, 10)),
        closeTo(80, 1e-9),
      );
    });

    test('rule impact separates followed from broken', () {
      final a = Analytics.from([
        _ruled({'r1': true}, 100),
        _ruled({'r1': false}, -50),
        _ruled({'r1': false}, -30),
      ], startingBalance: 1000);
      final rows = a.ruleImpact(
        (id) => id == 'r1' ? 'Wait for confirmation' : null,
      );
      expect(rows.single.followed.count, 1);
      expect(rows.single.broken.count, 2);
      expect(rows.single.broken.net, closeTo(-80, 1e-9));
    });
  });

  group('reviews and instruments', () {
    test('weeks start on Monday', () {
      expect(Review.weekStart(DateTime(2026, 12, 23)), DateTime(2026, 12, 21));
      expect(
        Review.endOf(ReviewPeriod.week, DateTime(2026, 12, 21)),
        DateTime(2026, 12, 28),
      );
    });

    test('a custom instrument replaces the built-in one', () {
      expect(Instrument.bySymbol('XAUUSD')!.contractSize, 100);
      Instrument.setCustom(const [
        Instrument(
          symbol: 'XAUUSD',
          name: 'My broker gold',
          assetClass: AssetClass.metals,
          base: 'XAU',
          quote: 'USD',
          pipSize: 0.1,
          contractSize: 10,
          unit: 'oz',
          custom: true,
        ),
      ]);
      expect(Instrument.bySymbol('XAUUSD')!.contractSize, 10);
      expect(Instrument.bySymbol('gold')!.contractSize, 10);
    });
  });
}
