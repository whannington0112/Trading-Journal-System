enum FlowKind { deposit, withdrawal }

class CashFlow {
  const CashFlow({
    required this.id,
    required this.kind,
    required this.amount,
    required this.occurredAt,
    this.note = '',
  });

  factory CashFlow.fromRow(Map<String, dynamic> r) => CashFlow(
        id: r['id'] as String,
        kind: FlowKind.values.byName(r['kind'] as String),
        amount: r['amount'] is num
            ? (r['amount'] as num).toDouble()
            : double.parse(r['amount'].toString()),
        occurredAt: DateTime.parse(r['occurred_at'] as String).toLocal(),
        note: (r['note'] as String?) ?? '',
      );

  final String id;
  final FlowKind kind;
  final double amount; // always positive
  final DateTime occurredAt;
  final String note;

  /// +amount for a deposit, -amount for a withdrawal.
  double get signed => kind == FlowKind.deposit ? amount : -amount;

  Map<String, dynamic> toRow(String accountId) => {
        'id': id,
        'account_id': accountId,
        'kind': kind.name,
        'amount': amount,
        'occurred_at': occurredAt.toUtc().toIso8601String(),
        'note': note.isEmpty ? null : note,
      };
}