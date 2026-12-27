import 'package:material_ui/material_ui.dart';

import '../data/accounts_controller.dart';
import '../models/account.dart';
import '../utils/formatters.dart';
import 'account_setup_screen.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key, required this.controller});

  final AccountsController controller;

  Future<void> _delete(BuildContext context, Account a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${a.name}"?'),
        content: const Text(
          'This permanently deletes the account with all its trades and funds '
          'history. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final err = await controller.delete(a.id);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Trading accounts')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final active = controller.active;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final a in controller.accounts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          onTap: () => controller.select(a.id),
                          leading: Icon(
                            a.id == active?.id ? Icons.radio_button_checked : Icons.radio_button_off,
                            color: a.id == active?.id ? theme.colorScheme.primary : null,
                          ),
                          title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${a.broker.isEmpty ? 'No broker' : a.broker} · ${a.currency} · started with ${formatCurrency(a.startingBalance, a.currency)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AccountSetupScreen(controller: controller, existing: a),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(context, a),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => AccountSetupScreen(controller: controller)),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Add another account'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tap an account to switch to it. Use separate accounts for live, demo and prop-firm trading so your stats stay clean.',
                    style: theme.textTheme.bodySmall,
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