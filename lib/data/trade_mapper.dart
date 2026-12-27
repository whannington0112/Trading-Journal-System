import '../models/trade.dart';

double _d(Object? v) => v is num ? v.toDouble() : double.parse(v.toString());
double? _dn(Object? v) => v == null ? null : _d(v);
DateTime? _dt(Object? v) =>
    v == null ? null : DateTime.parse(v as String).toLocal();

Map<String, dynamic> tradeToRow(Trade t, String accountId) => {
      'id': t.id,
      'account_id': accountId,
      'symbol': t.symbol,
      'direction': t.direction.name,
      'entry_price': t.entryPrice,
      'exit_price': t.exitPrice,
      'stop_loss': t.stopLoss,
      'take_profit': t.takeProfit,
      'lot_size': t.lotSize,
      'pip_size': t.pipSize,
      'pip_value': t.pipValue,
      'profit': t.profit,
      'commission': t.commission,
      'swap': t.swap,
      'opened_at': t.openedAt.toUtc().toIso8601String(),
      'closed_at': t.closedAt?.toUtc().toIso8601String(),
      'strategy': t.strategy,
      'tags': t.tags,
      'emotion': t.emotion?.name,
      'followed_plan': t.followedPlan,
      'mistakes': t.mistakes,
      'rule_checks': t.ruleChecks,
      'rating': t.rating,
      'notes': t.notes,
      'entry_image': t.entryImage,
      'exit_image': t.exitImage,
    };

Trade tradeFromRow(Map<String, dynamic> r) {
  final emotion = r['emotion'] as String?;
  List<String> strings(Object? v) =>
      ((v as List?) ?? const []).map((e) => e.toString()).toList();

  return Trade(
    id: r['id'] as String,
    symbol: r['symbol'] as String,
    direction: TradeDirection.values.byName(r['direction'] as String),
    entryPrice: _d(r['entry_price']),
    lotSize: _d(r['lot_size']),
    pipSize: _d(r['pip_size']),
    pipValue: _d(r['pip_value']),
    openedAt: _dt(r['opened_at'])!,
    exitPrice: _dn(r['exit_price']),
    stopLoss: _dn(r['stop_loss']),
    takeProfit: _dn(r['take_profit']),
    profit: _dn(r['profit']),
    closedAt: _dt(r['closed_at']),
    commission: _dn(r['commission']) ?? 0,
    swap: _dn(r['swap']) ?? 0,
    strategy: (r['strategy'] as String?) ?? '',
    tags: strings(r['tags']),
    emotion: emotion == null ? null : Emotion.values.byName(emotion),
    followedPlan: (r['followed_plan'] as bool?) ?? true,
    mistakes: strings(r['mistakes']),
    ruleChecks: ((r['rule_checks'] as Map?) ?? const {})
        .map<String, bool>((k, v) => MapEntry(k.toString(), v == true)),
    rating: (r['rating'] as num?)?.toInt() ?? 0,
    notes: (r['notes'] as String?) ?? '',
    entryImage: r['entry_image'] as String?,
    exitImage: r['exit_image'] as String?,
  );
}