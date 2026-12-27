import 'package:material_ui/material_ui.dart';

import '../models/trade.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/pickers.dart';

enum CloseOutcome { tp, sl, be, manual }

Future<Trade?> showCloseTradeSheet(
  BuildContext context, {
  required Trade trade,
  required CloseOutcome outcome,
  required String currency,
}) {
  return showModalBottomSheet<Trade>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _CloseSheet(trade: trade, outcome: outcome, currency: currency),
  );
}

class _CloseSheet extends StatefulWidget {
  const _CloseSheet({required this.trade, required this.outcome, required this.currency});

  final Trade trade;
  final CloseOutcome outcome;
  final String currency;

  @override
  State<_CloseSheet> createState() => _CloseSheetState();
}

class _CloseSheetState extends State<_CloseSheet> {
  late final TextEditingController _exit;
  late final TextEditingController _swap;
  late final TextEditingController _profit;
  late DateTime _closedAt;
  bool _profitTouched = false;
  String? _error;

  Trade get _t => widget.trade;

  @override
  void initState() {
    super.initState();
    final preset = switch (widget.outcome) {
      CloseOutcome.tp => _t.takeProfit,
      CloseOutcome.sl => _t.stopLoss,
      CloseOutcome.be => _t.entryPrice,
      CloseOutcome.manual => null,
    };
    _exit = TextEditingController(text: preset == null ? '' : formatNumber(preset));
    _swap = TextEditingController();
    _profit = TextEditingController();
    _closedAt = DateTime.now();
    _recompute();
    _exit.addListener(_onInput);
    _swap.addListener(_onInput);
  }

  @override
  void dispose() {
    _exit.dispose();
    _swap.dispose();
    _profit.dispose();
    super.dispose();
  }

  void _onInput() {
    _recompute();
    setState(() {});
  }

  void _recompute() {
    if (_profitTouched) return;
    final ex = parseNumber(_exit.text);
    final sw = parseNumber(_swap.text, amount: true) ?? 0;
    _profit.text = ex == null || ex <= 0
        ? ''
        : _t.estimateNet(ex, swap: sw).toStringAsFixed(currencyDecimals(widget.currency));
  }

  Trade? _candidate() {
    final ex = parseNumber(_exit.text);
    final p = parseNumber(_profit.text, amount: true);
    if (ex == null || ex <= 0 || p == null) return null;
    return _t.copyWith(
      exitPrice: ex,
      profit: p,
      closedAt: _closedAt,
      swap: parseNumber(_swap.text, amount: true) ?? 0,
    );
  }

  void _save() {
    final c = _candidate();
    if (c == null) {
      setState(() => _error = 'Enter the exit price and the net result.');
      return;
    }
    if (_closedAt.isBefore(_t.openedAt)) {
      setState(() => _error = 'Close time must be after the open time.');
      return;
    }
    Navigator.of(context).pop(c);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final cur = widget.currency;
    final c = _candidate();
    final p = c?.profit;
    final r = c?.rMultiple;
    final label = switch (widget.outcome) {
      CloseOutcome.tp => 'Take profit hit',
      CloseOutcome.sl => 'Stop loss hit',
      CloseOutcome.be => 'Break-even',
      CloseOutcome.manual => 'Close trade',
    };
    final missingPreset = (widget.outcome == CloseOutcome.tp && _t.takeProfit == null) ||
        (widget.outcome == CloseOutcome.sl && _t.stopLoss == null);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$label · ${_t.symbol} ${_t.direction == TradeDirection.buy ? 'buy' : 'sell'}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Entry ${formatNumber(_t.entryPrice)} · ${formatNumber(_t.lotSize, maxDecimals: 3)} lots',
              style: TextStyle(color: muted),
            ),
            if (missingPreset) ...[
              const SizedBox(height: 8),
              Text(
                'No ${widget.outcome == CloseOutcome.tp ? 'take profit' : 'stop loss'} was saved on this trade, so enter the exit price.',
                style: const TextStyle(color: Colors.orange),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _exit,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Exit price'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _swap,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: InputDecoration(
                      labelText: 'Swap',
                      hintText: '0',
                      suffixText: currencySymbol(cur).trim(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _profit,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: InputDecoration(
                labelText: 'Net P/L (after costs)',
                suffixText: currencySymbol(cur).trim(),
                helperText: _profitTouched
                    ? 'Your figure'
                    : 'Estimated from the price move and commission. Replace it with your broker\'s exact figure if it differs.',
                helperMaxLines: 3,
              ),
              onChanged: (_) => setState(() => _profitTouched = true),
            ),
            const SizedBox(height: 16),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final d = await pickDateTime(context, _closedAt, first: _t.openedAt);
                if (d != null) setState(() => _closedAt = d);
              },
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Closed at',
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                child: Text(formatDateTime(_closedAt)),
              ),
            ),
            if (p != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (p > 0 ? AppTheme.profit : (p < 0 ? AppTheme.loss : muted)).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        p > 0 ? 'Win' : (p < 0 ? 'Loss' : 'Break-even'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '${formatMoney(p, cur)}${r != null ? '  ·  ${r.toStringAsFixed(2)}R' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(onPressed: _save, child: const Text('Save as closed')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}