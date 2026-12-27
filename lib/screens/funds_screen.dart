import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../data/trade_store.dart';
import '../models/cash_flow.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/pickers.dart';
import '../widgets/app_card.dart';

class FundsScreen extends StatelessWidget {
  const FundsScreen({super.key, required this.store});

  final TradeStore store;

  void _toast(BuildContext context, String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _addFlow(BuildContext context, FlowKind kind) async {
    final flow = await showModalBottomSheet<CashFlow>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FlowSheet(
        kind: kind,
        currency: store.currency,
        maxWithdraw: store.currentBalance,
      ),
    );
    if (flow == null) return;
    final err = await store.addFlow(flow);
    if (err != null && context.mounted) _toast(context, err);
  }

  Future<void> _match(BuildContext context) async {
    final cur = store.currency;
    final ctrl = TextEditingController();
    final actual = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Match broker balance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The app shows ${formatCurrency(store.currentBalance, cur)}. Enter the '
              'balance your broker shows right now. The difference (swaps, fees, '
              'interest) is recorded as an adjustment.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Broker balance',
                suffixText: currencySymbol(cur).trim(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = parseNumber(ctrl.text, amount: true);
              if (v != null && v >= 0) Navigator.pop(ctx, v);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (actual == null || !context.mounted) return;

    final diff = actual - store.currentBalance;
    if (diff.abs() < 0.005) {
      _toast(context, 'Your balance already matches.');
      return;
    }
    final err = await store.addFlow(CashFlow(
      id: const Uuid().v4(),
      kind: diff > 0 ? FlowKind.deposit : FlowKind.withdrawal,
      amount: diff.abs(),
      occurredAt: DateTime.now(),
      note: 'Balance adjustment',
    ));
    if (context.mounted) {
      _toast(context, err ?? 'Adjustment of ${formatMoney(diff, cur)} recorded.');
    }
  }

  Future<void> _delete(BuildContext context, CashFlow f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text('Your balance will be recalculated without it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await store.removeFlow(f.id);
    if (err != null && context.mounted) _toast(context, err);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: const Text('Balance & funds')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final cur = store.currency;
          String money(double v) => formatMoney(v, cur);
          Widget line(String k, String v, {Color? color, bool bold = false}) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(k, style: TextStyle(color: bold ? null : muted, fontWeight: bold ? FontWeight.w700 : null)),
                    ),
                    Text(v, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
                  ],
                ),
              );
          final pl = store.tradingProfit;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  AppCard(
                    title: 'Current balance',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatCurrency(store.currentBalance, cur),
                          style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 12),
                        line('Starting balance', formatCurrency(store.startingBalance, cur)),
                        line('Deposits', money(store.deposits), color: AppTheme.profit),
                        line('Withdrawals', money(-store.withdrawals),
                            color: store.withdrawals == 0 ? null : AppTheme.loss),
                        line('Trading result (closed trades)', money(pl),
                            color: pl == 0 ? null : (pl > 0 ? AppTheme.profit : AppTheme.loss)),
                        const Divider(height: 20),
                        line('Balance', formatCurrency(store.currentBalance, cur), bold: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _addFlow(context, FlowKind.deposit),
                        icon: const Icon(Icons.add),
                        label: const Text('Add funds'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _addFlow(context, FlowKind.withdrawal),
                        icon: const Icon(Icons.remove),
                        label: const Text('Withdraw'),
                      ),
                      TextButton.icon(
                        onPressed: () => _match(context),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: const Text('Match broker balance'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Won and lost trades change your balance automatically. Use '
                    'deposits and withdrawals only for money moved in or out of the '
                    'account. They never count as profit or loss in your analytics.',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    title: 'Ledger',
                    padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
                    child: store.flows.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('No deposits or withdrawals yet.'),
                          )
                        : Column(
                            children: [
                              for (final f in store.flows)
                                ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: (f.kind == FlowKind.deposit ? AppTheme.profit : AppTheme.loss)
                                        .withValues(alpha: 0.14),
                                    child: Icon(
                                      f.kind == FlowKind.deposit ? Icons.south_west : Icons.north_east,
                                      color: f.kind == FlowKind.deposit ? AppTheme.profit : AppTheme.loss,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(
                                    f.note.isEmpty
                                        ? (f.kind == FlowKind.deposit ? 'Deposit' : 'Withdrawal')
                                        : f.note,
                                  ),
                                  subtitle: Text(formatDate(f.occurredAt)),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        money(f.signed),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: f.signed > 0 ? AppTheme.profit : AppTheme.loss,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete',
                                        onPressed: () => _delete(context, f),
                                        icon: const Icon(Icons.delete_outline),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FlowSheet extends StatefulWidget {
  const _FlowSheet({required this.kind, required this.currency, required this.maxWithdraw});

  final FlowKind kind;
  final String currency;
  final double maxWithdraw;

  @override
  State<_FlowSheet> createState() => _FlowSheetState();
}

class _FlowSheetState extends State<_FlowSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(CashFlow(
      id: const Uuid().v4(),
      kind: widget.kind,
      amount: parseNumber(_amount.text, amount: true)!,
      occurredAt: _date,
      note: _note.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final deposit = widget.kind == FlowKind.deposit;
    final cur = widget.currency;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(deposit ? 'Add funds' : 'Withdraw funds',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  suffixText: currencySymbol(cur).trim(),
                ),
                validator: (v) {
                  final n = parseNumber(v, amount: true);
                  if (n == null || n <= 0) return 'Enter an amount above 0';
                  if (!deposit && n > widget.maxWithdraw + 0.005) {
                    return 'That is more than your balance (${formatCurrency(widget.maxWithdraw, cur)})';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  final d = await pickDateTime(context, _date, last: DateTime.now());
                  if (d != null) setState(() => _date = d);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    suffixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(formatDateTime(_date)),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: _save, child: Text(deposit ? 'Add funds' : 'Withdraw')),
            ],
          ),
        ),
      ),
    );
  }
}