import 'package:material_ui/material_ui.dart';

import '../models/trade.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class TradeTile extends StatelessWidget {
  const TradeTile({super.key, required this.trade});

  final Trade trade;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isBuy = trade.direction == TradeDirection.buy;
    final color = trade.isWin ? AppTheme.profit : AppTheme.loss;

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.secondaryContainer,
          child: Icon(
            isBuy ? Icons.trending_up : Icons.trending_down,
            color: scheme.onSecondaryContainer,
          ),
        ),
        title: Text(
          trade.pair,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${isBuy ? 'Buy' : 'Sell'} • ${trade.lotSize} lots • ${formatDate(trade.date)}',
        ),
        trailing: Text(
          formatMoney(trade.profit),
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}