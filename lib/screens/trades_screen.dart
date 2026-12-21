import 'package:material_ui/material_ui.dart';

import '../models/trade.dart';
import '../widgets/trade_tile.dart';
import 'add_trade_screen.dart';

class TradesScreen extends StatefulWidget {
  const TradesScreen({super.key});

  @override
  State<TradesScreen> createState() => _TradesScreenState();
}

class _TradesScreenState extends State<TradesScreen> {
  // Still sample data. Saving to the device comes in the next step.
  final List<Trade> _trades = [
    Trade(
      id: '1',
      pair: 'EUR/USD',
      direction: TradeDirection.buy,
      entryPrice: 1.0850,
      exitPrice: 1.0890,
      lotSize: 0.10,
      profit: 40.00,
      date: DateTime(2026, 12, 15),
    ),
    Trade(
      id: '2',
      pair: 'GBP/JPY',
      direction: TradeDirection.sell,
      entryPrice: 191.20,
      exitPrice: 191.55,
      lotSize: 0.05,
      profit: -17.50,
      date: DateTime(2026, 12, 16),
    ),
    Trade(
      id: '3',
      pair: 'XAU/USD',
      direction: TradeDirection.buy,
      entryPrice: 2650.0,
      exitPrice: 2662.5,
      lotSize: 0.02,
      profit: 25.00,
      date: DateTime(2026, 12, 18),
    ),
  ];

  Future<void> _addTrade() async {
    final trade = await Navigator.of(context).push<Trade>(
      MaterialPageRoute(builder: (_) => const AddTradeScreen()),
    );
    if (trade == null || !mounted) return;
    setState(() {
      _trades.add(trade);
      _trades.sort((a, b) => b.date.compareTo(a.date)); // newest first
    });
  }

  @override
  void initState() {
    super.initState();
    _trades.sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trade Journal')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: _trades.isEmpty
              ? const _EmptyState()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _trades.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      TradeTile(trade: _trades[index]),
                ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTrade,
        icon: const Icon(Icons.add),
        label: const Text('Add trade'),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'No trades yet.\nTap "Add trade" to log your first one.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}