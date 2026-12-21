enum TradeDirection { buy, sell }

class Trade {
  final String id;
  final String pair;
  final TradeDirection direction;
  final double entryPrice;
  final double exitPrice;
  final double lotSize;
  final double profit; // money made or lost, e.g. 42.50 or -18.00
  final DateTime date;
  final String notes;

  const Trade({
    required this.id,
    required this.pair,
    required this.direction,
    required this.entryPrice,
    required this.exitPrice,
    required this.lotSize,
    required this.profit,
    required this.date,
    this.notes = '',
  });

  bool get isWin => profit > 0;

  // Used in step 4 to save trades to the device.
  Map<String, dynamic> toJson() => {
        'id': id,
        'pair': pair,
        'direction': direction.name,
        'entryPrice': entryPrice,
        'exitPrice': exitPrice,
        'lotSize': lotSize,
        'profit': profit,
        'date': date.toIso8601String(),
        'notes': notes,
      };

  factory Trade.fromJson(Map<String, dynamic> json) => Trade(
        id: json['id'] as String,
        pair: json['pair'] as String,
        direction: TradeDirection.values.byName(json['direction'] as String),
        entryPrice: (json['entryPrice'] as num).toDouble(),
        exitPrice: (json['exitPrice'] as num).toDouble(),
        lotSize: (json['lotSize'] as num).toDouble(),
        profit: (json['profit'] as num).toDouble(),
        date: DateTime.parse(json['date'] as String),
        notes: (json['notes'] as String?) ?? '',
      );
}