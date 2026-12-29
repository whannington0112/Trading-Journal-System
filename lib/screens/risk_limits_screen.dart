import 'package:material_ui/material_ui.dart';

import '../data/workspace.dart';
import '../models/risk_limits.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';

class RiskLimitsScreen extends StatefulWidget {
  const RiskLimitsScreen({super.key});

  @override
  State<RiskLimitsScreen> createState() => _RiskLimitsScreenState();
}

class _RiskLimitsScreenState extends State<RiskLimitsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _risk;
  late final TextEditingController _daily;
  late final TextEditingController _trades;
  late final TextEditingController _dd;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final l = Workspace.current!.risk.limits;
    String n(double? v) => v == null ? '' : formatNumber(v, maxDecimals: 2);
    _risk = TextEditingController(text: n(l.maxRiskPct));
    _daily = TextEditingController(text: n(l.dailyLossPct));
    _trades = TextEditingController(text: l.maxTradesPerDay?.toString() ?? '');
    _dd = TextEditingController(text: n(l.maxDrawdownPct));
  }

  @override
  void dispose() {
    for (final c in [_risk, _daily, _trades, _dd]) {
      c.dispose();
    }
    super.dispose();
  }

  void _preset(String risk, String daily, String trades, String dd) {
    setState(() {
      _risk.text = risk;
      _daily.text = daily;
      _trades.text = trades;
      _dd.text = dd;
    });
  }

  String? _pct(String? v) {
    if ((v ?? '').trim().isEmpty) return null;
    final n = parseNumber(v);
    return (n == null || n <= 0 || n > 100) ? 'Enter 0.1 to 100, or leave blank' : null;
  }

  String? _count(String? v) {
    if ((v ?? '').trim().isEmpty) return null;
    final n = int.tryParse(v!.trim());
    return (n == null || n < 1) ? 'Enter a whole number, or leave blank' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final limits = RiskLimits(
      maxRiskPct: parseNumber(_risk.text),
      dailyLossPct: parseNumber(_daily.text),
      maxTradesPerDay: int.tryParse(_trades.text.trim()),
      maxDrawdownPct: parseNumber(_dd.text),
    );
    final err = await Workspace.current!.risk.save(limits);
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final theme = Theme.of(context);

    Widget field(String label, TextEditingController c, String? Function(String?) v,
            {String? suffix, bool integer = false}) =>
        TextFormField(
          controller: c,
          keyboardType: integer
              ? TextInputType.number
              : const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, suffixText: suffix, hintText: 'Off'),
          validator: v,
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Risk limits')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Text(
                  'Limits for this account. Leave a field blank to turn it off. The app '
                  'reminds you when you are close or past a limit, and tags trades you '
                  'log after breaching one so you can see what that costs.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                gap,
                AppCard(
                  title: 'Examples to start from',
                  subtitle: 'Change them to suit your own plan',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      ActionChip(
                        label: const Text('Cautious'),
                        onPressed: () => _preset('1', '3', '4', '8'),
                      ),
                      ActionChip(
                        label: const Text('Prop-firm style'),
                        onPressed: () => _preset('1', '5', '', '10'),
                      ),
                      ActionChip(
                        label: const Text('Clear all'),
                        onPressed: () => _preset('', '', '', ''),
                      ),
                    ],
                  ),
                ),
                gap,
                AppCard(
                  title: 'Your limits',
                  child: Column(
                    children: [
                      field('Risk per trade', _risk, _pct, suffix: '% of balance'),
                      gap,
                      field('Daily loss', _daily, _pct, suffix: '% of balance'),
                      gap,
                      field('Trades per day', _trades, _count, integer: true),
                      gap,
                      field('Drawdown from peak', _dd, _pct, suffix: '%'),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Save limits'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}