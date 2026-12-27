import 'package:material_ui/material_ui.dart';

import '../models/trade.dart';
import '../screens/close_trade_sheet.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class OpenTradeCard extends StatelessWidget {
  const OpenTradeCard({
    super.key,
    required this.trade,
    required this.currency,
    required this.onTap,
    required this.onClose,
  });

  final Trade trade;
  final String currency;
  final VoidCallback onTap;
  final void Function(CloseOutcome outcome) onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = scheme.onSurfaceVariant;
    final isBuy = trade.direction == TradeDirection.buy;
    final risk = trade.riskAmount;
    final rr = trade.plannedRR;
    final small = FilledButton.styleFrom(minimumSize: const Size(0, 40));

    Widget fact(String label, String value) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.labelSmall?.copyWith(color: muted)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        );

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.secondaryContainer,
                    child: Icon(
                      isBuy ? Icons.trending_up : Icons.trending_down,
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(trade.symbol, style: theme.textTheme.titleMedium),
                        Text(
                          '${isBuy ? 'Buy' : 'Sell'} · ${formatNumber(trade.lotSize, maxDecimals: 3)} lots · opened ${timeAgo(trade.openedAt)}',
                          style: theme.textTheme.bodySmall?.copyWith(color: muted),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'OPEN',
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 28,
                runSpacing: 10,
                children: [
                  fact('Entry', formatNumber(trade.entryPrice)),
                  fact('Stop loss', trade.stopLoss == null ? '—' : formatNumber(trade.stopLoss!)),
                  fact('Take profit', trade.takeProfit == null ? '—' : formatNumber(trade.takeProfit!)),
                  fact('Risk', risk == null ? '—' : formatCurrency(risk, currency)),
                  if (rr != null) fact('R : R', '1 : ${rr.toStringAsFixed(2)}'),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    style: small,
                    onPressed: () => onClose(CloseOutcome.tp),
                    icon: const Icon(Icons.flag, size: 18, color: AppTheme.profit),
                    label: const Text('TP hit'),
                  ),
                  FilledButton.tonalIcon(
                    style: small,
                    onPressed: () => onClose(CloseOutcome.sl),
                    icon: const Icon(Icons.block, size: 18, color: AppTheme.loss),
                    label: const Text('SL hit'),
                  ),
                  FilledButton.tonalIcon(
                    style: small,
                    onPressed: () => onClose(CloseOutcome.be),
                    icon: const Icon(Icons.drag_handle, size: 18),
                    label: const Text('Break-even'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => onClose(CloseOutcome.manual),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Close…'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}