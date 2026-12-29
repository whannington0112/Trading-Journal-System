import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/account.dart';
import '../models/cash_flow.dart';
import '../models/trade.dart';
import 'cash_flow_repository.dart';
import 'trade_mapper.dart';
import 'trade_repository.dart';

SupabaseClient get _db => Supabase.instance.client;

class SupabaseTradeRepository implements TradeRepository {
  static const _page = 1000;

  @override
  Future<List<Trade>> fetchAll(String accountId) async {
    final out = <Trade>[];
    var from = 0;
    while (true) {
      final rows = await _db
          .from('trades')
          .select()
          .eq('account_id', accountId)
          .order('opened_at', ascending: false)
          .order('id')
          .range(from, from + _page - 1);
      out.addAll(rows.map<Trade>((r) => tradeFromRow(r)));
      if (rows.length < _page) break;
      from += _page;
    }
    return out;
  }

  @override
  Stream<List<Trade>> watchAll(String accountId) {
    return _db
        .from('trades')
        .stream(primaryKey: ['id'])
        .eq('account_id', accountId)
        .map((rows) => rows.map<Trade>((r) => tradeFromRow(r)).toList());
  }

  @override
  Future<void> upsert(String accountId, Trade trade) async {
    await _db.from('trades').upsert(tradeToRow(trade, accountId));
  }

  @override
  Future<void> upsertMany(String accountId, List<Trade> trades) async {
    for (var i = 0; i < trades.length; i += 200) {
      await _db
          .from('trades')
          .upsert(
            [
              for (final t in trades.skip(i).take(200))
                tradeToRow(t, accountId),
            ],
            onConflict: 'account_id,external_id',
            ignoreDuplicates: true,
          );
    }
  }

  @override
  Future<void> delete(String id) async {
    await _db.from('trades').delete().eq('id', id);
  }
}

class SupabaseCashFlowRepository implements CashFlowRepository {
  @override
  Future<List<CashFlow>> fetchAll(String accountId) async {
    final rows = await _db
        .from('cash_flows')
        .select()
        .eq('account_id', accountId)
        .order('occurred_at', ascending: false);
    return rows.map<CashFlow>((r) => CashFlow.fromRow(r)).toList();
  }

  @override
  Future<void> add(String accountId, CashFlow flow) async {
    await _db.from('cash_flows').insert(flow.toRow(accountId));
  }

  @override
  Future<void> delete(String id) async {
    await _db.from('cash_flows').delete().eq('id', id);
  }
}

class SupabaseAccountRepository {
  Future<List<Account>> fetchAll() async {
    final rows = await _db.from('accounts').select().order('created_at');
    return rows.map<Account>((r) => Account.fromRow(r)).toList();
  }

  Future<Account> create({
    required String name,
    required String currency,
    required double startingBalance,
    String broker = '',
  }) async {
    final row = await _db
        .from('accounts')
        .insert({
          'name': name,
          'broker': broker.isEmpty ? null : broker,
          'currency': currency,
          'starting_balance': startingBalance,
        })
        .select()
        .single();
    return Account.fromRow(row);
  }

  Future<void> update(Account a) async {
    await _db
        .from('accounts')
        .update({
          'name': a.name,
          'broker': a.broker.isEmpty ? null : a.broker,
          'starting_balance': a.startingBalance,
        })
        .eq('id', a.id);
  }

  Future<void> delete(String id) async {
    await _db.from('accounts').delete().eq('id', id);
  }
}
