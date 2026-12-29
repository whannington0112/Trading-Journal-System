import '../models/trade.dart';
import 'csv_codec.dart';
import 'formatters.dart';

const exportHeaders = [
  'id', 'symbol', 'direction', 'lots', 'opened', 'closed', 'entry', 'exit',
  'stop_loss', 'take_profit', 'commission', 'swap', 'net_profit', 'r_multiple',
  'strategy', 'tags', 'emotion', 'mistakes', 'notes',
];

/// Spreadsheets treat cells starting with = + @ as formulas. Free text from
/// the journal is neutralised so a note can never run as one.
String _text(String s) =>
    (s.startsWith('=') || s.startsWith('+') || s.startsWith('@')) ? "'$s" : s;

String tradesToCsv(List<Trade> trades) {
  final sorted = [...trades]..sort((a, b) => a.openedAt.compareTo(b.openedAt));
  final rows = <List<String>>[exportHeaders];
  for (final t in sorted) {
    final closedAt = t.closedAt;
    final exit = t.exitPrice;
    final sl = t.stopLoss;
    final tp = t.takeProfit;
    final profit = t.profit;
    rows.add([
      t.externalId ?? t.id,
      t.symbol,
      t.direction.name,
      formatNumber(t.lotSize, maxDecimals: 3),
      formatDateTime(t.openedAt),
      closedAt == null ? '' : formatDateTime(closedAt),
      formatNumber(t.entryPrice),
      exit == null ? '' : formatNumber(exit),
      sl == null ? '' : formatNumber(sl),
      tp == null ? '' : formatNumber(tp),
      t.commission.toStringAsFixed(2),
      t.swap.toStringAsFixed(2),
      profit == null ? '' : profit.toStringAsFixed(2),
      t.rMultiple?.toStringAsFixed(2) ?? '',
      _text(t.strategy),
      _text(t.tags.join(', ')),
      t.emotion?.name ?? '',
      _text(t.mistakes.join(', ')),
      _text(t.notes),
    ]);
  }
  return toCsv(rows);
}