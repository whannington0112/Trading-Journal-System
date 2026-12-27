class Account {
  const Account({
    required this.id,
    required this.name,
    required this.currency,
    required this.startingBalance,
    this.broker = '',
  });

  factory Account.fromRow(Map<String, dynamic> r) => Account(
        id: r['id'] as String,
        name: r['name'] as String,
        broker: (r['broker'] as String?) ?? '',
        currency: (r['currency'] as String).trim(),
        startingBalance: r['starting_balance'] is num
            ? (r['starting_balance'] as num).toDouble()
            : double.parse(r['starting_balance'].toString()),
      );

  final String id;
  final String name;
  final String broker;
  final String currency;
  final double startingBalance;

  Account copyWith({String? name, String? broker, double? startingBalance}) => Account(
        id: id,
        name: name ?? this.name,
        broker: broker ?? this.broker,
        currency: currency,
        startingBalance: startingBalance ?? this.startingBalance,
      );
}