import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../utils/trading_math.dart';
import '../../widgets/app_card.dart';
import '../../widgets/result_card.dart';

class CompoundingTab extends StatefulWidget {
  const CompoundingTab({super.key, required this.currency, this.balance});

  final String currency;
  final double? balance;

  @override
  State<CompoundingTab> createState() => _CompoundingTabState();
}

class _CompoundingTabState extends State<CompoundingTab> {
  static const _maxPeriods = 520;

  final _start = TextEditingController();
  final _rate = TextEditingController();
  final _periods = TextEditingController();
  final _deposit = TextEditingController();
  String _unit = 'Month';

  @override
  void dispose() {
    for (final c in [_start, _rate, _periods, _deposit]) {
      c.dispose();
    }
    super.dispose();
  }

  String _money(double v) => formatCurrency(v, widget.currency);

  Widget _field(
    String label,
    TextEditingController c, {
    String? suffix,
    bool integer = false,
    bool signed = false,
  }) {
    return TextField(
      controller: c,
      keyboardType: integer
          ? TextInputType.number
          : TextInputType.numberWithOptions(decimal: true, signed: signed),
      decoration: InputDecoration(labelText: label, suffixText: suffix),
      onChanged: (_) => setState(() {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final theme = Theme.of(context);
    final sym = currencySymbol(widget.currency).trim();

    final start = parseNumber(_start.text, amount: true);
    final rate = parseNumber(_rate.text);
    final periods = int.tryParse(_periods.text.trim());
    final deposit = parseNumber(_deposit.text, amount: true) ?? 0;

    List<CompoundRow>? rows;
    double deposited = 0;
    if (start != null &&
        start >= 0 &&
        rate != null &&
        rate > -100 &&
        periods != null &&
        periods >= 1 &&
        periods <= _maxPeriods) {
      rows = projectCompounding(
        startBalance: start,
        ratePercent: rate,
        periods: periods,
        depositPerPeriod: deposit,
      );
      deposited = start + deposit * periods;
    }

    final bal = widget.balance;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              title: 'Plan',
              trailing: (bal != null && bal > 0)
                  ? TextButton(
                      onPressed: () => setState(
                        () => _start.text = formatNumber(bal, maxDecimals: 2),
                      ),
                      child: const Text('Use my balance'),
                    )
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _field('Starting balance', _start, suffix: sym),
                  gap,
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'Day', label: Text('Daily')),
                      ButtonSegment(value: 'Week', label: Text('Weekly')),
                      ButtonSegment(value: 'Month', label: Text('Monthly')),
                    ],
                    selected: {_unit},
                    onSelectionChanged: (s) => setState(() => _unit = s.first),
                  ),
                  gap,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _field('Return per period', _rate,
                            suffix: '%', signed: true),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _field('Number of periods', _periods, integer: true),
                      ),
                    ],
                  ),
                  gap,
                  _field('Deposit each period (optional)', _deposit, suffix: sym),
                ],
              ),
            ),
            gap,
            if (rows == null)
              Text('Enter a starting balance, a return %, and 1 to $_maxPeriods periods.')
            else ...[
              ResultCard(
                title: 'Projection',
                bigFirst: true,
                rows: [
                  ('Final balance', _money(rows.last.end)),
                  ('Total deposited', _money(deposited)),
                  ('Total profit', formatMoney(rows.last.end - deposited, widget.currency)),
                  if (deposited > 0)
                    (
                      'Return on money put in',
                      '${((rows.last.end - deposited) / deposited * 100).toStringAsFixed(1)}%'
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Assumes the same return every period and that deposits are '
                'added at the start of each period. Real results vary, so '
                'treat this as a planning tool, not a forecast.',
                style: theme.textTheme.bodySmall,
              ),
              gap,
              AppCard(
                title: 'Period by period',
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: SizedBox(
                  height: 360,
                  child: ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (context, i) {
                      final r = rows![i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Text('$_unit ${r.period}'),
                        title: Text(_money(r.end)),
                        trailing: Text(
                          formatMoney(r.growth, widget.currency),
                          style: TextStyle(
                            color: r.growth >= 0 ? AppTheme.profit : AppTheme.loss,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}