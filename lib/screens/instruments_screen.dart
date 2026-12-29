import 'package:material_ui/material_ui.dart';

import '../data/workspace.dart';
import '../models/instrument.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/instrument_picker.dart';

class InstrumentsScreen extends StatelessWidget {
  const InstrumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Workspace.current!.instruments;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Instruments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const InstrumentFormScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add instrument'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Text(
                  'Brokers define contract sizes and pips differently. Save yours here '
                  'and every calculator, trade form and import will use it. Use the same '
                  'symbol as a built-in instrument (like XAUUSD) to replace its specs.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                if (store.items.isEmpty)
                  const AppCard(child: Text('You have not saved any instruments yet.'))
                else
                  for (final i in store.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => InstrumentFormScreen(existing: i)),
                          ),
                          title: Text(i.symbol, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${i.assetClass.label}: 1 lot = ${i.contractLabel}, ${i.pipDescription}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final err = await store.remove(i.symbol);
                              if (err != null && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                              }
                            },
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class InstrumentFormScreen extends StatefulWidget {
  const InstrumentFormScreen({super.key, this.existing});

  final Instrument? existing;

  @override
  State<InstrumentFormScreen> createState() => _InstrumentFormScreenState();
}

class _InstrumentFormScreenState extends State<InstrumentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _symbol;
  late final TextEditingController _name;
  late final TextEditingController _quote;
  late final TextEditingController _pip;
  late final TextEditingController _contract;
  late final TextEditingController _minLot;
  late final TextEditingController _lotStep;
  late AssetClass _class;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final i = widget.existing;
    _symbol = TextEditingController(text: i?.symbol ?? '');
    _name = TextEditingController(text: i?.name ?? '');
    _quote = TextEditingController(text: i?.quote ?? 'USD');
    _pip = TextEditingController(text: i == null ? '' : formatNumber(i.pipSize, maxDecimals: 8));
    _contract = TextEditingController(text: i == null ? '' : formatNumber(i.contractSize, maxDecimals: 4));
    _minLot = TextEditingController(text: formatNumber(i?.minLot ?? 0.01, maxDecimals: 4));
    _lotStep = TextEditingController(text: formatNumber(i?.lotStep ?? 0.01, maxDecimals: 4));
    _class = i?.assetClass ?? AssetClass.forex;
  }

  @override
  void dispose() {
    for (final c in [_symbol, _name, _quote, _pip, _contract, _minLot, _lotStep]) {
      c.dispose();
    }
    super.dispose();
  }

  void _prefill(Instrument i) {
    setState(() {
      _symbol.text = i.symbol;
      _name.text = i.name;
      _quote.text = i.quote;
      _pip.text = formatNumber(i.pipSize, maxDecimals: 8);
      _contract.text = formatNumber(i.contractSize, maxDecimals: 4);
      _minLot.text = formatNumber(i.minLot, maxDecimals: 4);
      _lotStep.text = formatNumber(i.lotStep, maxDecimals: 4);
      _class = i.assetClass;
    });
  }

  String? _positive(String? v) {
    final n = parseNumber(v);
    return (n == null || n <= 0) ? 'Enter a number above 0' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final symbol = Instrument.normalize(_symbol.text);
    final name = _name.text.trim();
    final inst = Instrument(
      symbol: symbol,
      name: name.isEmpty ? symbol : name,
      assetClass: _class,
      base: (_class == AssetClass.forex && symbol.length >= 6) ? symbol.substring(0, 3) : symbol,
      quote: _quote.text.trim().toUpperCase(),
      pipSize: parseNumber(_pip.text)!,
      contractSize: parseNumber(_contract.text)!,
      unit: 'units',
      minLot: parseNumber(_minLot.text)!,
      lotStep: parseNumber(_lotStep.text)!,
      custom: true,
    );
    final err = await Workspace.current!.instruments.save(inst);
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
    Widget row(Widget a, Widget b) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)],
        );
    Widget num(String label, TextEditingController c, {String? hint}) => TextFormField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, hintText: hint),
          validator: _positive,
        );

    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Add instrument' : 'Edit instrument')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (widget.existing == null) ...[
                  AppCard(
                    title: 'Start from an existing instrument',
                    subtitle: 'Optional: copies its specs so you only change what differs',
                    child: InstrumentPicker(showPopular: false, label: 'Search', onSelected: _prefill),
                  ),
                  gap,
                ],
                AppCard(
                  title: 'Specification',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _symbol,
                        enabled: widget.existing == null,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(labelText: 'Symbol', hintText: 'XAUUSD'),
                        validator: (v) {
                          final s = Instrument.normalize(v ?? '');
                          return (s.length < 2 || s.length > 20) ? 'Use 2 to 20 letters or digits' : null;
                        },
                      ),
                      gap,
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Name (optional)'),
                      ),
                      gap,
                      row(
                        DropdownButtonFormField<AssetClass>(
                          initialValue: _class,
                          decoration: const InputDecoration(labelText: 'Type'),
                          items: [
                            for (final c in AssetClass.values)
                              DropdownMenuItem(value: c, child: Text(c.label)),
                          ],
                          onChanged: (v) => setState(() => _class = v ?? _class),
                        ),
                        TextFormField(
                          controller: _quote,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(labelText: 'Quote currency'),
                          validator: (v) => RegExp(r'^[A-Za-z]{3}$').hasMatch((v ?? '').trim())
                              ? null
                              : 'Use a 3-letter code',
                        ),
                      ),
                      gap,
                      row(
                        num('Pip size', _pip, hint: '0.0001'),
                        num('Contract size', _contract, hint: 'units per 1.00 lot'),
                      ),
                      gap,
                      row(num('Minimum lot', _minLot), num('Lot step', _lotStep)),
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
                      : const Text('Save instrument'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}