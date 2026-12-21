import 'package:material_ui/material_ui.dart';

import '../models/trade.dart';
import '../utils/formatters.dart';

class AddTradeScreen extends StatefulWidget {
  const AddTradeScreen({super.key});

  @override
  State<AddTradeScreen> createState() => _AddTradeScreenState();
}

class _AddTradeScreenState extends State<AddTradeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pairCtrl = TextEditingController();
  final _entryCtrl = TextEditingController();
  final _exitCtrl = TextEditingController();
  final _lotCtrl = TextEditingController();
  final _profitCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  TradeDirection _direction = TradeDirection.buy;
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _pairCtrl.dispose();
    _entryCtrl.dispose();
    _exitCtrl.dispose();
    _lotCtrl.dispose();
    _profitCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double? _parse(String? v) => double.tryParse((v ?? '').trim().replaceAll(',', '.'));

  String? _validatePair(String? v) {
    if (v == null || v.trim().length < 3) return 'Enter a pair, e.g. EUR/USD';
    return null;
  }

  String? _validatePositive(String? v) {
    final n = _parse(v);
    if (n == null || n <= 0) return 'Enter a number greater than 0';
    return null;
  }

  String? _validateAnyNumber(String? v) {
    if (_parse(v) == null) return 'Enter a number, e.g. 42.5 or -18';
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final trade = Trade(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      pair: _pairCtrl.text.trim().toUpperCase(),
      direction: _direction,
      entryPrice: _parse(_entryCtrl.text)!,
      exitPrice: _parse(_exitCtrl.text)!,
      lotSize: _parse(_lotCtrl.text)!,
      profit: _parse(_profitCtrl.text)!,
      date: _date,
      notes: _notesCtrl.text.trim(),
    );
    Navigator.of(context).pop(trade);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    const decimal = TextInputType.numberWithOptions(decimal: true);

    return Scaffold(
      appBar: AppBar(title: const Text('New trade')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextFormField(
                  controller: _pairCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Pair',
                    hintText: 'EUR/USD',
                  ),
                  validator: _validatePair,
                ),
                gap,
                SegmentedButton<TradeDirection>(
                  segments: const [
                    ButtonSegment(
                      value: TradeDirection.buy,
                      label: Text('Buy'),
                      icon: Icon(Icons.trending_up),
                    ),
                    ButtonSegment(
                      value: TradeDirection.sell,
                      label: Text('Sell'),
                      icon: Icon(Icons.trending_down),
                    ),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (s) =>
                      setState(() => _direction = s.first),
                ),
                gap,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _entryCtrl,
                        keyboardType: decimal,
                        decoration:
                            const InputDecoration(labelText: 'Entry price'),
                        validator: _validatePositive,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _exitCtrl,
                        keyboardType: decimal,
                        decoration:
                            const InputDecoration(labelText: 'Exit price'),
                        validator: _validatePositive,
                      ),
                    ),
                  ],
                ),
                gap,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _lotCtrl,
                        keyboardType: decimal,
                        decoration:
                            const InputDecoration(labelText: 'Lot size'),
                        validator: _validatePositive,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _profitCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Profit / loss (\$)',
                          hintText: '-18.50',
                        ),
                        validator: _validateAnyNumber,
                      ),
                    ),
                  ],
                ),
                gap,
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Date',
                      suffixIcon: Icon(Icons.calendar_today),
                    ),
                    child: Text(formatDate(_date)),
                  ),
                ),
                gap,
                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.check),
                  label: const Text('Save trade'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}