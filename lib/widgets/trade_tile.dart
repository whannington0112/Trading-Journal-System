import 'package:material_ui/material_ui.dart';

import '../models/trade.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class TradeTile extends StatelessWidget {
  const TradeTile({
    super.key,
    required this.trade,
    this.currency = 'USD',
    this.onTap,
  });

  final Trade trade;
  final String currency;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isBuy = trade.direction == TradeDirection.buy;
    final profit = trade.profit;
    final r = trade.rMultiple;

    final Color color;
    if (!trade.isClosed) {
      color = scheme.primary;
    } else if (profit == 0) {
      color = scheme.onSurfaceVariant;
    } else {
      color = trade.isWin ? AppTheme.profit : AppTheme.loss;
    }

    final details = [
      isBuy ? 'Buy' : 'Sell',
      '${formatNumber(trade.lotSize, maxDecimals: 2)} lots',
      formatDate(trade.date),
      if (trade.strategy.isNotEmpty) trade.strategy,
    ].join(' • ');

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: scheme.secondaryContainer,
          child: Icon(
            isBuy ? Icons.trending_up : Icons.trending_down,
            color: scheme.onSecondaryContainer,
          ),
        ),
        title: Text(
          trade.symbol,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              profit == null ? 'OPEN' : formatMoney(profit, currency),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            if (r != null)
              Text(
                '${r.toStringAsFixed(2)}R',
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        ),
      ),
    );
  }
}