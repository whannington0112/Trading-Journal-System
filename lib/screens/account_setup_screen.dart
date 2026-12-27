import 'package:material_ui/material_ui.dart';

import '../data/accounts_controller.dart';
import '../data/auth_service.dart';
import '../models/account.dart';
import '../utils/formatters.dart';

const _currencies = [
  'USD', 'EUR', 'GBP', 'UGX', 'KES', 'ZAR', 'NGN', 'JPY', 'AUD', 'CAD', 'CHF',
];

class AccountSetupScreen extends StatefulWidget {
  const AccountSetupScreen({
    super.key,
    required this.controller,
    this.existing,
    this.firstRun = false,
  });

  final AccountsController controller;
  final Account? existing;
  final bool firstRun;

  @override
  State<AccountSetupScreen> createState() => _AccountSetupScreenState();
}

class _AccountSetupScreenState extends State<AccountSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _broker;
  late final TextEditingController _balance;
  late String _currency;
  bool _busy = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _name = TextEditingController(text: a?.name ?? '');
    _broker = TextEditingController(text: a?.broker ?? '');
    _balance = TextEditingController(
      text: a == null ? '' : formatNumber(a.startingBalance, maxDecimals: 2),
    );
    _currency = a?.currency ?? 'USD';
  }

  @override
  void dispose() {
    _name.dispose();
    _broker.dispose();
    _balance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final balance = parseNumber(_balance.text, amount: true)!;
    final String? error;
    if (_editing) {
      error = await widget.controller.update(widget.existing!.copyWith(
        name: _name.text.trim(),
        broker: _broker.text.trim(),
        startingBalance: balance,
      ));
    } else {
      error = await widget.controller.create(
        name: _name.text.trim(),
        broker: _broker.text.trim(),
        currency: _currency,
        startingBalance: balance,
      );
    }
    if (!mounted) return;
    if (error != null) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    if (!widget.firstRun) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing
            ? 'Edit account'
            : (widget.firstRun ? 'Set up your account' : 'Add account')),
        actions: [
          if (widget.firstRun)
            TextButton(onPressed: AuthService().signOut, child: const Text('Sign out')),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (widget.firstRun)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Text(
                      'Add the trading account you want to journal. You can add more later.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Account name',
                    hintText: 'e.g. Live account, Demo, Prop challenge',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Give the account a name' : null,
                ),
                gap,
                TextFormField(
                  controller: _broker,
                  decoration: const InputDecoration(labelText: 'Broker (optional)'),
                ),
                gap,
                DropdownButtonFormField<String>(
                  initialValue: _currency,
                  decoration: InputDecoration(
                    labelText: 'Account currency',
                    helperText: _editing ? 'Cannot be changed after trades are logged' : null,
                  ),
                  items: [
                    for (final c in _currencies) DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: _editing ? null : (v) => setState(() => _currency = v ?? _currency),
                ),
                gap,
                TextFormField(
                  controller: _balance,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Starting balance',
                    helperText: _editing
                        ? 'To record money you added or took out, use Balance & funds instead.'
                        : null,
                    helperMaxLines: 2,
                  ),
                  validator: (v) {
                    final n = parseNumber(v, amount: true);
                    return (n == null || n < 0) ? 'Enter 0 or more' : null;
                  },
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
                      : Text(_editing ? 'Save changes' : 'Create account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}