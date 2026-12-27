import 'package:flutter/foundation.dart';

import '../models/account.dart';
import 'supabase_repositories.dart';

class AccountsController extends ChangeNotifier {
  AccountsController(this.repository);

  final SupabaseAccountRepository repository;
  final List<Account> _accounts = [];
  String? _activeId;
  bool _loading = false;
  String? _error;

  bool get loading => _loading;
  String? get error => _error;
  List<Account> get accounts => List.unmodifiable(_accounts);
  Account? get active => _accounts.where((a) => a.id == _activeId).firstOrNull;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final fetched = await repository.fetchAll();
      _accounts
        ..clear()
        ..addAll(fetched);
      if (_activeId == null ||
          !_accounts.any((account) => account.id == _activeId)) {
        _activeId = _accounts.firstOrNull?.id;
      }
    } catch (e) {
      debugPrint('Loading accounts failed: $e');
      _error = 'Could not load your accounts. Check your connection.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void select(String id) {
    if (!_accounts.any((account) => account.id == id)) return;
    _activeId = id;
    notifyListeners();
  }

  Future<String?> create({
    required String name,
    required String broker,
    required String currency,
    required double startingBalance,
  }) async {
    try {
      final account = await repository.create(
        name: name,
        broker: broker,
        currency: currency,
        startingBalance: startingBalance,
      );
      _accounts.add(account);
      _activeId = account.id;
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Creating account failed: $e');
      return 'Could not create the account. Check your connection.';
    }
  }

  Future<String?> update(Account account) async {
    try {
      await repository.update(account);
      final index = _accounts.indexWhere((a) => a.id == account.id);
      if (index >= 0) _accounts[index] = account;
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Updating account failed: $e');
      return 'Could not update the account. Check your connection.';
    }
  }

  Future<String?> delete(String id) async {
    try {
      await repository.delete(id);
      _accounts.removeWhere((account) => account.id == id);
      if (_activeId == id) _activeId = _accounts.firstOrNull?.id;
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Deleting account failed: $e');
      return 'Could not delete the account. Check your connection.';
    }
  }
}
