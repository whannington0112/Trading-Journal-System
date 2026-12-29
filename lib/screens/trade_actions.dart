import 'package:material_ui/material_ui.dart';

import '../data/trade_store.dart';
import '../models/trade.dart';
import 'add_trade_screen.dart';

Future<void> openTradeForm(
  BuildContext context,
  TradeStore store, {
  Trade? existing,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final trade = await Navigator.of(context).push<Trade>(
    MaterialPageRoute(
      builder: (_) => AddTradeScreen(
        existing: existing,
        currency: store.currency,
        balance: store.currentBalance,
        strategies: store.strategies,
      ),
    ),
  );
  if (trade == null) return;
  final error = await store.upsert(trade);
  if (error != null) messenger.showSnackBar(SnackBar(content: Text(error)));
}