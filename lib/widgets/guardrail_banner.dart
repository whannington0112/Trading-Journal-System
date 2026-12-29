import 'package:material_ui/material_ui.dart';

import '../data/workspace.dart';
import '../theme/app_theme.dart';
import '../utils/guardrails.dart';

/// Shows nothing until a limit you set is close or reached.
class GuardrailBanner extends StatelessWidget {
  const GuardrailBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final w = Workspace.current;
    if (w == null) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: Listenable.merge([w.trades, w.risk]),
      builder: (context, _) {
        final report = evaluateGuardrails(
          limits: w.risk.limits,
          trades: w.trades.trades,
          flows: w.trades.flows,
          startingBalance: w.trades.startingBalance,
          now: DateTime.now(),
          currency: w.trades.currency,
        );
        final alerts = report.alerts;
        if (alerts.isEmpty) return const SizedBox.shrink();

        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            children: [
              for (final a in alerts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Builder(builder: (context) {
                    final hard = a.status == GuardStatus.breached;
                    final color = hard ? AppTheme.loss : AppTheme.gold;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: color.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(hard ? Icons.block : Icons.warning_amber_rounded, color: color),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(a.detail, style: theme.textTheme.bodySmall),
                                if (hard)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'You set this limit to protect your account. This is a reminder, not advice.',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
            ],
          ),
        );
      },
    );
  }
}