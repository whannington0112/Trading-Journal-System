import 'package:uuid/uuid.dart';

import '../models/instrument.dart';
import '../models/trade.dart';
import 'csv_codec.dart';
import 'formatters.dart';

class ImportIssue {
  const ImportIssue(this.line, this.message);
  final int line;
  final String message;
}

class ImportResult {
  const ImportResult({
    required this.trades,
    required this.duplicates,
    required this.skipped,
    required this.issues,
    required this.missingColumns,
    required this.hasCostColumns,
    required this.profitIsNet,
  });

  final List<Trade> trades;
  final int duplicates;
  final int skipped; // balance rows, open positions, and other non-trades
  final List<ImportIssue> issues;
  final List<String> missingColumns;
  final bool hasCostColumns;
  final bool profitIsNet;

  bool get usable => missingColumns.isEmpty;
}

const _aliases = <String, List<String>>{
  'symbol': ['symbol', 'item', 'instrument', 'pair', 'market', 'ticker'],
  'type': ['type', 'direction', 'side', 'action', 'buysell'],
  'lots': ['lots', 'volume', 'size', 'quantity', 'qty', 'lotsize'],
  'opentime': ['opentime', 'timeopen', 'opened', 'opendate', 'entrytime', 'entrydate'],
  'closetime': ['closetime', 'timeclose', 'closed', 'closedate', 'exittime', 'exitdate'],
  'openprice': ['openprice', 'priceopen', 'entryprice', 'entry'],
  'closeprice': ['closeprice', 'priceclose', 'exitprice', 'exit'],
  'sl': ['sl', 'stoploss', 'stop', 'stoplossprice'],
  'tp': ['tp', 'takeprofit', 'target', 'takeprofitprice'],
  'commission': ['commission', 'fee', 'fees', 'comm'],
  'swap': ['swap', 'rollover', 'interest'],
  'profit': ['profit', 'pl', 'pnl', 'netprofit', 'netpl', 'netpnl', 'result', 'realizedpl'],
  'id': ['ticket', 'order', 'orderid', 'position', 'positionid', 'deal', 'id', 'tradeid'],
  'strategy': ['strategy', 'setup'],
  'tags': ['tags'],
  'notes': ['notes', 'comment', 'comments'],
  'emotion': ['emotion'],
  'mistakes': ['mistakes'],
  // MetaTrader reports repeat these headers: the first is the open, the second the close.
  'price': ['price'],
  'time': ['time'],
};

const _required = [
  'symbol', 'type', 'lots', 'opentime', 'closetime', 'openprice', 'closeprice', 'profit',
];

String _norm(String h) => h.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

Map<String, int> _mapColumns(List<String> header) {
  final lookup = <String, String>{
    for (final e in _aliases.entries)
      for (final a in e.value) a: e.key,
  };
  final cols = <String, int>{};
  var priceSeen = 0;
  var timeSeen = 0;
  for (var i = 0; i < header.length; i++) {
    var key = lookup[_norm(header[i])];
    if (key == null) continue;
    if (key == 'price') key = priceSeen++ == 0 ? 'openprice' : 'closeprice';
    if (key == 'time') key = timeSeen++ == 0 ? 'opentime' : 'closetime';
    cols.putIfAbsent(key, () => i);
  }
  return cols;
}

/// Reads "2026.12.18 10:30:15", "2026-12-18 10:30", "18/12/2026 10:30" and
/// "12/18/2026 2:30 PM". Times are taken as written (no time-zone shift).
/// An ambiguous 03/04/2026 follows [dayFirst]; 18/12 or 12/18 is unambiguous.
DateTime? parseImportDate(String raw, {bool dayFirst = true}) {
  final s = raw.trim().replaceFirst('T', ' ');
  if (s.isEmpty) return null;

  DateTime? build(int y, int mo, int d, int h, int mi, int sec) {
    final dt = DateTime(y, mo, d, h, mi, sec);
    return (dt.year == y && dt.month == mo && dt.day == d) ? dt : null;
  }

  final iso = RegExp(
    r'^(\d{4})[.\-/](\d{1,2})[.\-/](\d{1,2})(?:\s+(\d{1,2}):(\d{2})(?::(\d{2}))?)?',
  ).firstMatch(s);
  if (iso != null) {
    return build(
      int.parse(iso[1]!),
      int.parse(iso[2]!),
      int.parse(iso[3]!),
      int.tryParse(iso[4] ?? '') ?? 0,
      int.tryParse(iso[5] ?? '') ?? 0,
      int.tryParse(iso[6] ?? '') ?? 0,
    );
  }

  final loc = RegExp(
    r'^(\d{1,2})[.\-/](\d{1,2})[.\-/](\d{4})(?:\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*(AM|PM)?)?$',
    caseSensitive: false,
  ).firstMatch(s);
  if (loc == null) return null;

  final a = int.parse(loc[1]!);
  final b = int.parse(loc[2]!);
  var first = dayFirst;
  if (a > 12) first = true;
  if (b > 12) first = false;
  final day = first ? a : b;
  final month = first ? b : a;

  var hour = int.tryParse(loc[4] ?? '') ?? 0;
  final ampm = loc[7]?.toUpperCase();
  if (ampm == 'PM' && hour < 12) hour += 12;
  if (ampm == 'AM' && hour == 12) hour = 0;
  return build(
    int.parse(loc[3]!),
    month,
    day,
    hour,
    int.tryParse(loc[5] ?? '') ?? 0,
    int.tryParse(loc[6] ?? '') ?? 0,
  );
}

String _hash(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16);
}

/// Turns a broker or MetaTrader CSV into closed trades.
///
/// - Net result: when a file has commission or swap columns and a plain
///   "Profit" column (the MetaTrader layout), profit is gross and we subtract
///   the costs. A "Net Profit" column is used as is. Override with [profitIsNet].
/// - Pip value: taken from the instrument when it can be derived exactly,
///   otherwise worked out from the trade's own result.
/// - Stop loss: the one recorded in the report. If you moved your stop after
///   entry, R-multiples reflect the final stop, not the first.
ImportResult parseTradesCsv(
  String text, {
  required String accountCurrency,
  required Set<String> knownIds,
  bool dayFirst = true,
  bool? profitIsNet,
}) {
  final rows = parseCsv(text);
  ImportResult empty(List<String> missing) => ImportResult(
        trades: const [],
        duplicates: 0,
        skipped: 0,
        issues: const [],
        missingColumns: missing,
        hasCostColumns: false,
        profitIsNet: true,
      );
  if (rows.length < 2) return empty(_required);

  final header = rows.first;
  final cols = _mapColumns(header);
  final missing = [for (final r in _required) if (!cols.containsKey(r)) r];
  if (missing.isNotEmpty) return empty(missing);

  final hasCosts = cols.containsKey('commission') || cols.containsKey('swap');
  final looksNet = _norm(header[cols['profit']!]).contains('net');
  final net = profitIsNet ?? (looksNet || !hasCosts);

  final trades = <Trade>[];
  final issues = <ImportIssue>[];
  final seen = <String>{};
  var duplicates = 0;
  var skipped = 0;

  for (var i = 1; i < rows.length; i++) {
    final row = rows[i];
    final line = i + 1;
    String cell(String k) {
      final idx = cols[k];
      return (idx == null || idx >= row.length) ? '' : row[idx].trim();
    }

    String free(String k) {
      final v = cell(k);
      return v.startsWith("'") ? v.substring(1) : v;
    }

    final typeText = cell('type').toLowerCase();
    final TradeDirection? dir = (typeText == 'buy' || typeText == 'long')
        ? TradeDirection.buy
        : (typeText == 'sell' || typeText == 'short')
            ? TradeDirection.sell
            : null;
    if (dir == null) {
      skipped++; // balance, deposit, pending orders, blank lines
      continue;
    }
    if (cell('closetime').isEmpty || cell('closeprice').isEmpty) {
      skipped++; // still open
      continue;
    }

    void problem(String m) => issues.add(ImportIssue(line, m));

    final symbolText = cell('symbol');
    final inst = Instrument.bySymbol(symbolText);
    if (inst == null) {
      problem('Unknown symbol "$symbolText". Add it under Instruments, then import again.');
      continue;
    }
    final lots = parseNumber(cell('lots'));
    final open = parseNumber(cell('openprice'));
    final close = parseNumber(cell('closeprice'));
    final gross = parseNumber(cell('profit'), amount: true);
    final openedAt = parseImportDate(cell('opentime'), dayFirst: dayFirst);
    final closedAt = parseImportDate(cell('closetime'), dayFirst: dayFirst);
    if (lots == null || lots <= 0 || open == null || open <= 0 || close == null || close <= 0) {
      problem('Missing or invalid volume or prices.');
      continue;
    }
    if (gross == null) {
      problem('Missing or invalid profit.');
      continue;
    }
    if (openedAt == null || closedAt == null) {
      problem('Could not read the dates. Try switching the date format.');
      continue;
    }
    if (closedAt.isBefore(openedAt)) {
      problem('Close time is before open time.');
      continue;
    }

    final commission = (parseNumber(cell('commission'), amount: true) ?? 0).abs();
    final swap = parseNumber(cell('swap'), amount: true) ?? 0;
    final netProfit = net ? gross : gross - commission + swap;

    var slValue = parseNumber(cell('sl'));
    var tpValue = parseNumber(cell('tp'));
    if (slValue != null && (slValue <= 0 || (dir == TradeDirection.buy ? slValue >= open : slValue <= open))) {
      slValue = null; // 0 means "none" in MetaTrader; wrong-side stops are ignored
    }
    if (tpValue != null && (tpValue <= 0 || (dir == TradeDirection.buy ? tpValue <= open : tpValue >= open))) {
      tpValue = null;
    }

    final resultPips = (dir == TradeDirection.buy ? close - open : open - close) / inst.pipSize;
    var pipValue = inst.pipValue(accountCurrency: accountCurrency, price: open);
    if (pipValue == null && resultPips.abs() >= 3) {
      final grossResult = netProfit + commission - swap;
      final implied = grossResult / (resultPips * lots);
      if (implied.isFinite && implied > 0) pipValue = implied;
    }
    if (pipValue == null) {
      problem('Cannot work out the pip value for ${inst.symbol} '
          '(quoted in ${inst.quote}, account in $accountCurrency). '
          'Set its pip value under Instruments.');
      continue;
    }

    final idCell = cell('id');
    final external = idCell.isNotEmpty
        ? idCell
        : 'csv-${_hash('${inst.symbol}|${dir.name}|${openedAt.toIso8601String()}|$lots|$open')}';
    if (knownIds.contains(external) || !seen.add(external)) {
      duplicates++;
      continue;
    }

    final emotionText = cell('emotion').toLowerCase();
    Emotion? emotion;
    for (final e in Emotion.values) {
      if (e.name == emotionText) emotion = e;
    }
    List<String> list(String k) => free(k)
        .split(RegExp(r'[,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    trades.add(Trade(
      id: const Uuid().v4(),
      symbol: inst.symbol,
      direction: dir,
      entryPrice: open,
      exitPrice: close,
      stopLoss: slValue,
      takeProfit: tpValue,
      lotSize: lots,
      pipSize: inst.pipSize,
      pipValue: pipValue,
      profit: netProfit,
      commission: commission,
      swap: swap,
      openedAt: openedAt,
      closedAt: closedAt,
      strategy: free('strategy'),
      tags: list('tags').map((s) => s.toLowerCase()).toList(),
      emotion: emotion,
      mistakes: list('mistakes'),
      notes: free('notes'),
      externalId: external,
    ));
  }

  return ImportResult(
    trades: trades,
    duplicates: duplicates,
    skipped: skipped,
    issues: issues,
    missingColumns: const [],
    hasCostColumns: hasCosts,
    profitIsNet: net,
  );
}