import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/instrument.dart';
import '../models/playbook_item.dart';
import '../models/review.dart';
import '../models/risk_limits.dart';
import 'trade_store.dart';

SupabaseClient get _db => Supabase.instance.client;

const _saveError = 'Could not save. Check your connection and try again.';

class PlaybookStore extends ChangeNotifier {
  List<PlaybookItem> _items = const [];
  bool _loading = false;
  bool _disposed = false;

  bool get loading => _loading;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  List<PlaybookItem> _active(PlaybookKind k) =>
      _items.where((i) => i.kind == k && !i.archived).toList();

  List<PlaybookItem> get rules => _active(PlaybookKind.rule);
  List<PlaybookItem> get mistakes => _active(PlaybookKind.mistake);

  /// Includes retired items, so old trades still show their rule names.
  PlaybookItem? byId(String id) {
    for (final i in _items) {
      if (i.id == id) return i;
    }
    return null;
  }

  int get _nextPosition =>
      _items.fold<int>(-1, (m, i) => i.position > m ? i.position : m) + 1;

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      final rows = await _db
          .from('playbook_items')
          .select()
          .order('position')
          .order('created_at');
      _items = rows.map<PlaybookItem>((r) => PlaybookItem.fromRow(r)).toList();
    } catch (e) {
      debugPrint('Loading playbook failed: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<String?> _write(List<PlaybookItem> changed) async {
    try {
      await _db.from('playbook_items').upsert([
        for (final i in changed) i.toRow(),
      ]);
      final byId = {for (final i in _items) i.id: i};
      for (final i in changed) {
        byId[i.id] = i;
      }
      _items = byId.values.toList()
        ..sort((a, b) => a.position.compareTo(b.position));
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Saving playbook failed: $e');
      return _saveError;
    }
  }

  Future<String?> add(PlaybookKind kind, String label) => _write([
    PlaybookItem(
      id: const Uuid().v4(),
      kind: kind,
      label: label.trim(),
      position: _nextPosition,
    ),
  ]);

  Future<String?> addAll(PlaybookKind kind, List<String> labels) {
    var p = _nextPosition;
    return _write([
      for (final l in labels)
        PlaybookItem(
          id: const Uuid().v4(),
          kind: kind,
          label: l,
          position: p++,
        ),
    ]);
  }

  Future<String?> rename(PlaybookItem i, String label) =>
      _write([i.copyWith(label: label.trim())]);

  Future<String?> archive(PlaybookItem i) =>
      _write([i.copyWith(archived: true)]);
}

class ReviewStore extends ChangeNotifier {
  ReviewStore(this.accountId);

  final String accountId;
  List<Review> _items = const [];
  bool _disposed = false;

  List<Review> get items => _items;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Review? find(ReviewPeriod p, DateTime start) {
    for (final r in _items) {
      final s = r.periodStart;
      if (r.period == p &&
          s.year == start.year &&
          s.month == start.month &&
          s.day == start.day) {
        return r;
      }
    }
    return null;
  }

  Future<void> load() async {
    try {
      final rows = await _db
          .from('reviews')
          .select()
          .eq('account_id', accountId)
          .order('period_start', ascending: false)
          .limit(500);
      _items = rows.map<Review>((r) => Review.fromRow(r)).toList();
      notifyListeners();
    } catch (e) {
      debugPrint('Loading reviews failed: $e');
    }
  }

  Future<String?> save(Review r) async {
    try {
      await _db.from('reviews').upsert(r.toRow(accountId));
      _items = [r, ..._items.where((x) => x.id != r.id)];
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Saving review failed: $e');
      return _saveError;
    }
  }

  Future<String?> delete(String id) async {
    try {
      await _db.from('reviews').delete().eq('id', id);
      _items = _items.where((x) => x.id != id).toList();
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Deleting review failed: $e');
      return 'Could not delete the review. Try again.';
    }
  }
}

class RiskStore extends ChangeNotifier {
  RiskStore(this.accountId);

  final String accountId;
  RiskLimits _limits = const RiskLimits();
  bool _disposed = false;

  RiskLimits get limits => _limits;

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
    try {
      final row = await _db
          .from('risk_limits')
          .select()
          .eq('account_id', accountId)
          .maybeSingle();
      _limits = row == null ? const RiskLimits() : RiskLimits.fromRow(row);
      notifyListeners();
    } catch (e) {
      debugPrint('Loading risk limits failed: $e');
    }
  }

  Future<String?> save(RiskLimits l) async {
    try {
      await _db.from('risk_limits').upsert(l.toRow(accountId));
      _limits = l;
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Saving risk limits failed: $e');
      return _saveError;
    }
  }
}

class InstrumentStore extends ChangeNotifier {
  List<Instrument> _items = const [];
  bool _disposed = false;

  List<Instrument> get items => _items;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static double _d(Object? v) =>
      v is num ? v.toDouble() : double.parse(v.toString());

  static Instrument _fromRow(Map<String, dynamic> r) {
    final symbol = (r['symbol'] as String).toUpperCase();
    final cls = AssetClass.values.byName(r['asset_class'] as String);
    final name = ((r['name'] as String?) ?? '').trim();
    return Instrument(
      symbol: symbol,
      name: name.isEmpty ? symbol : name,
      assetClass: cls,
      base: (cls == AssetClass.forex && symbol.length >= 6)
          ? symbol.substring(0, 3)
          : symbol,
      quote: (r['quote'] as String).trim().toUpperCase(),
      pipSize: _d(r['pip_size']),
      contractSize: _d(r['contract_size']),
      unit: 'units',
      minLot: _d(r['min_lot']),
      lotStep: _d(r['lot_step']),
      custom: true,
    );
  }

  Future<void> load() async {
    try {
      final rows = await _db
          .from('custom_instruments')
          .select()
          .order('symbol');
      _items = rows.map<Instrument>((r) => _fromRow(r)).toList();
      Instrument.setCustom(_items);
      notifyListeners();
    } catch (e) {
      debugPrint('Loading instruments failed: $e');
    }
  }

  Future<String?> save(Instrument i) async {
    try {
      final uid = _db.auth.currentUser?.id;
      if (uid == null) return 'You are signed out. Sign in again.';
      await _db.from('custom_instruments').upsert({
        'user_id': uid,
        'symbol': i.symbol,
        'name': i.name,
        'asset_class': i.assetClass.name,
        'quote': i.quote,
        'pip_size': i.pipSize,
        'contract_size': i.contractSize,
        'min_lot': i.minLot,
        'lot_step': i.lotStep,
      }, onConflict: 'user_id,symbol');
      _items = [..._items.where((x) => x.symbol != i.symbol), i]
        ..sort((a, b) => a.symbol.compareTo(b.symbol));
      Instrument.setCustom(_items);
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Saving instrument failed: $e');
      return _saveError;
    }
  }

  Future<String?> remove(String symbol) async {
    try {
      await _db.from('custom_instruments').delete().eq('symbol', symbol);
      _items = _items.where((x) => x.symbol != symbol).toList();
      Instrument.setCustom(_items);
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Deleting instrument failed: $e');
      return 'Could not delete it. Try again.';
    }
  }
}

/// Everything tied to the signed-in account. Screens that are pushed on the
/// navigator cannot see widgets above it, so they read [current].
class Workspace {
  Workspace({required this.accountId, required this.trades})
    : playbook = PlaybookStore(),
      reviews = ReviewStore(accountId),
      instruments = InstrumentStore(),
      risk = RiskStore(accountId);

  static Workspace? current;

  final String accountId;
  final TradeStore trades;
  final PlaybookStore playbook;
  final ReviewStore reviews;
  final InstrumentStore instruments;
  final RiskStore risk;

  Future<void> load() => Future.wait([
    playbook.load(),
    reviews.load(),
    instruments.load(),
    risk.load(),
  ]);

  void dispose() {
    if (identical(current, this)) current = null;
    Instrument.setCustom(const []);
    playbook.dispose();
    reviews.dispose();
    instruments.dispose();
    risk.dispose();
  }
}
