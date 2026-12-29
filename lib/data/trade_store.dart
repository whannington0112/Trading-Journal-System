import 'package:flutter/foundation.dart';

import '../models/cash_flow.dart';
import '../models/trade.dart';
import 'cash_flow_repository.dart';
import 'trade_repository.dart';

class TradeStore extends ChangeNotifier {
  TradeStore({
    required this.repository,
    required this.accountId,
    this.currency = 'USD',
    this.startingBalance = 0,
    CashFlowRepository? flows,
  }) : _flowRepo = flows;

  final TradeRepository repository;
  final CashFlowRepository? _flowRepo;
  final String accountId;
  final String currency;

  /// Updated when the account is edited. No notify, because the parent
  /// rebuilds right after.
  double startingBalance;

  final List<Trade> _trades = [];
  final List<CashFlow> _flows = [];
  bool _loading = false;
  bool _disposed = false;
  String? _error;

  bool get loading => _loading;
  String? get error => _error;
  List<Trade> get trades => List.unmodifiable(_trades);
  List<CashFlow> get flows => List.unmodifiable(_flows);

  double get deposits => _flows
      .where((f) => f.kind == FlowKind.deposit)
      .fold<double>(0, (s, f) => s + f.amount);
  double get withdrawals => _flows
      .where((f) => f.kind == FlowKind.withdrawal)
      .fold<double>(0, (s, f) => s + f.amount);
  double get tradingProfit => _trades
      .where((t) => t.isClosed)
      .fold<double>(0, (s, t) => s + (t.profit ?? 0));

  /// Starting balance + deposits - withdrawals + net result of closed trades.
  double get currentBalance =>
      startingBalance + deposits - withdrawals + tradingProfit;

  /// Money at risk on trades that are still open (needs their stop losses).
  double get openRisk => _trades
      .where((t) => !t.isClosed)
      .fold<double>(0, (s, t) => s + (t.riskAmount ?? 0));

  List<String> get strategies {
    final s = <String>{
      for (final t in _trades)
        if (t.strategy.isNotEmpty) t.strategy,
    }.toList()..sort();
    return s;
  }

  void _sort() => _trades.sort((a, b) => b.date.compareTo(a.date));
  void _sortFlows() =>
      _flows.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final fetched = await repository.fetchAll(accountId);
      final fetchedFlows =
          await _flowRepo?.fetchAll(accountId) ?? const <CashFlow>[];
      _trades
        ..clear()
        ..addAll(fetched);
      _flows
        ..clear()
        ..addAll(fetchedFlows);
      _sort();
      _sortFlows();
    } catch (e) {
      debugPrint('Loading failed: $e');
      _error =
          'Could not load your journal. Check your connection and try again.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Returns null on success, or a message to show the user.
  Future<String?> upsert(Trade trade) async {
    final i = _trades.indexWhere((t) => t.id == trade.id);
    final previous = i >= 0 ? _trades[i] : null;
    if (i >= 0) {
      _trades[i] = trade;
    } else {
      _trades.add(trade);
    }

    _sort();
    notifyListeners();
    try {
      await repository.upsert(accountId, trade);
      return null;
    } catch (e) {
      debugPrint('Saving trade failed: $e');
      _trades.removeWhere((t) => t.id == trade.id);
      if (previous != null) _trades.add(previous);
      _sort();
      notifyListeners();
      return 'Could not save the trade. Check your connection and try again.';
    }
  }

  /// Adds many trades at once (CSV import). Returns null on success.
  Future<String?> importMany(List<Trade> trades) async {
    if (trades.isEmpty) return null;
    try {
      await repository.upsertMany(accountId, trades);
      _trades.addAll(trades);
      _sort();
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Import failed: $e');
      return 'The import failed. Check your connection and try again.';
    }
  }

  Future<String?> remove(String id) async {
    final i = _trades.indexWhere((t) => t.id == id);
    if (i < 0) return null;
    final removed = _trades.removeAt(i);
    notifyListeners();
    try {
      await repository.delete(id);
      return null;
    } catch (e) {
      debugPrint('Deleting trade failed: $e');
      _trades.add(removed);
      _sort();
      notifyListeners();
      return 'Could not delete the trade. Check your connection and try again.';
    }
  }

  Future<String?> addFlow(CashFlow flow) async {
    _flows.add(flow);
    _sortFlows();
    notifyListeners();
    try {
      await _flowRepo?.add(accountId, flow);
      return null;
    } catch (e) {
      debugPrint('Saving funds failed: $e');
      _flows.removeWhere((f) => f.id == flow.id);
      notifyListeners();
      return 'Could not save that. Check your connection and try again.';
    }
  }

  Future<String?> removeFlow(String id) async {
    final i = _flows.indexWhere((f) => f.id == id);
    if (i < 0) return null;
    final removed = _flows.removeAt(i);
    notifyListeners();
    try {
      await _flowRepo?.delete(id);
      return null;
    } catch (e) {
      debugPrint('Deleting funds entry failed: $e');
      _flows.add(removed);
      _sortFlows();
      notifyListeners();
      return 'Could not delete that entry. Try again.';
    }
  }
}
