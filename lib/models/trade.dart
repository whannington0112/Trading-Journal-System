enum TradeDirection { buy, sell }

enum Emotion { calm, confident, anxious, fearful, greedy, revenge, bored }

extension EmotionLabel on Emotion {
  String get label => '${name[0].toUpperCase()}${name.substring(1)}';
}

/// Common execution mistakes. In a later step you will be able to add your own.
const tradeMistakes = [
  'Moved stop loss',
  'Entered early',
  'Entered late',
  'Oversized position',
  'Exited early',
  'Revenge trade',
  'FOMO',
  'No valid setup',
];

class Trade {
  const Trade({
    required this.id,
    required this.symbol,
    required this.direction,
    required this.entryPrice,
    required this.lotSize,
    required this.pipSize,
    required this.pipValue,
    required this.openedAt,
    this.exitPrice,
    this.stopLoss,
    this.takeProfit,
    this.profit,
    this.closedAt,
    this.externalId,
    this.commission = 0,
    this.swap = 0,
    this.strategy = '',
    this.tags = const [],
    this.emotion,
    this.followedPlan = true,
    this.mistakes = const [],
    this.ruleChecks = const {},
    this.rating = 0,
    this.notes = '',
    this.entryImage,
    this.exitImage,
  });

  final String id;
  final String symbol;
  final TradeDirection direction;
  final double entryPrice;
  final double lotSize;
  final double pipSize; // price distance of one pip, e.g. 0.0001
  final double pipValue; // money per pip per 1.00 lot, in account currency
  final DateTime openedAt;

  final double? exitPrice;
  final double? stopLoss;
  final double? takeProfit;
  final double? profit; // NET result after commission and swap
  final DateTime? closedAt;
  final String? externalId;
  final double commission; // total cost paid (positive number)
  final double swap; // signed: negative means you paid

  final String strategy;
  final List<String> tags;
  final Emotion? emotion;
  final bool followedPlan;
  final List<String> mistakes;
  final Map<String, bool> ruleChecks;
  final int rating; // 0 = unrated, 1-5
  final String notes;
  final String? entryImage;
  final String? exitImage;

  bool get isClosed => exitPrice != null && profit != null;
  bool get isWin => (profit ?? 0) > 0;
  DateTime get date => closedAt ?? openedAt;
  Duration? get holdTime => closedAt?.difference(openedAt);

  /// Share of your rules followed (0 to 1). Without rules, the plan switch.
  double get planAdherence {
    if (ruleChecks.isNotEmpty) {
      return ruleChecks.values.where((v) => v).length / ruleChecks.length;
    }
    return followedPlan ? 1.0 : 0.0;
  }

  /// Result before commission and swap.
  double? get grossProfit {
    final p = profit;
    return p == null ? null : p + commission - swap;
  }

  double? get riskPips {
    final sl = stopLoss;
    return sl == null ? null : (entryPrice - sl).abs() / pipSize;
  }

  /// Money lost if the stop is hit: stop distance plus commission.
  double? get riskAmount {
    final rp = riskPips;
    return rp == null ? null : rp * pipValue * lotSize + commission;
  }

  double? get plannedRR {
    final sl = stopLoss;
    final tp = takeProfit;
    if (sl == null || tp == null) return null;
    final risk = (entryPrice - sl).abs();
    if (risk == 0) return null;
    return (tp - entryPrice).abs() / risk;
  }

  double? get resultPips {
    final ex = exitPrice;
    if (ex == null) return null;
    final diff = direction == TradeDirection.buy
        ? ex - entryPrice
        : entryPrice - ex;
    return diff / pipSize;
  }

  /// Result in units of initial risk (needs a stop loss).
  double? get rMultiple {
    final risk = riskAmount;
    final p = profit;
    if (risk == null || risk <= 0 || p == null) return null;
    return p / risk;
  }

  /// Estimated net result if the trade were closed at [exit]: price move
  /// x pip value x lots, minus commission, plus swap.
  double estimateNet(double exit, {double swap = 0}) {
    final diff = direction == TradeDirection.buy
        ? exit - entryPrice
        : entryPrice - exit;
    return diff / pipSize * pipValue * lotSize - commission + swap;
  }

  static const Object _unset = Object();

  /// Pass null explicitly to clear exitPrice, profit or closedAt (reopen).
  Trade copyWith({
    Object? exitPrice = _unset,
    Object? profit = _unset,
    Object? closedAt = _unset,
    double? swap,
  }) {
    return Trade(
      id: id,
      symbol: symbol,
      direction: direction,
      entryPrice: entryPrice,
      lotSize: lotSize,
      pipSize: pipSize,
      pipValue: pipValue,
      openedAt: openedAt,
      exitPrice: identical(exitPrice, _unset)
          ? this.exitPrice
          : exitPrice as double?,
      stopLoss: stopLoss,
      takeProfit: takeProfit,
      profit: identical(profit, _unset) ? this.profit : profit as double?,
      closedAt: identical(closedAt, _unset)
          ? this.closedAt
          : closedAt as DateTime?,
      externalId: externalId,
      commission: commission,
      swap: swap ?? this.swap,
      strategy: strategy,
      tags: tags,
      emotion: emotion,
      followedPlan: followedPlan,
      mistakes: mistakes,
      ruleChecks: ruleChecks,
      rating: rating,
      notes: notes,
      entryImage: entryImage,
      exitImage: exitImage,
    );
  }
}
