import '../models/trade.dart';

/// Where trades are stored. The app talks to this interface, so the database
/// can change without touching any screen.
abstract class TradeRepository {
  Future<List<Trade>> fetchAll(String accountId);
  Stream<List<Trade>> watchAll(String accountId) => const Stream.empty();
  Future<void> upsert(String accountId, Trade trade);
  Future<void> upsertMany(String accountId, List<Trade> trades);
  Future<void> delete(String id);
}

/// Used in tests.
class InMemoryTradeRepository implements TradeRepository {
  final Map<String, Trade> _byId = {};

  @override
  Stream<List<Trade>> watchAll(String accountId) => const Stream.empty();

  @override
  Future<List<Trade>> fetchAll(String accountId) async => _byId.values.toList();

  @override
  Future<void> upsert(String accountId, Trade trade) async {
    _byId[trade.id] = trade;
  }

  @override
  Future<void> upsertMany(String accountId, List<Trade> trades) async {
    for (final t in trades) {
      _byId[t.id] = t;
    }
  }

  @override
  Future<void> delete(String id) async {
    _byId.remove(id);
  }
}
