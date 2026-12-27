import 'package:material_ui/material_ui.dart';

import '../data/accounts_controller.dart';
import '../data/trade_store.dart';
import '../models/account.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import '../theme/theme_mode_scope.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/media_widgets.dart';
import 'accounts_screen.dart';
import 'funds_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.store,
    this.account,
    this.accounts,
    this.email,
    this.profile,
    this.onSignOut,
    this.onChangePassword,
    this.onSaveProfile,
    this.embedded = false,
  });

  final TradeStore store;
  final Account? account;
  final AccountsController? accounts;
  final String? email;
  final UserProfile? profile;
  final VoidCallback? onSignOut;
  final Future<void> Function()? onChangePassword;
  final Future<void> Function(UserProfile profile)? onSaveProfile;
  final bool embedded;

  Future<void> _changePassword(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await onChangePassword!();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Password reset link sent to your email.'),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not send the link. Try again later.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final a = account;
    final p = profile ?? const UserProfile();
    final name = p.name.isEmpty ? 'Trader' : p.name;

    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: EdgeInsets.all(embedded ? 20 : 16),
          children: [
            if (embedded) ...[
              Row(
                children: [
                  Icon(Icons.show_chart, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Hangs Trading Journal',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
            AppCard(
              title: 'Appearance',
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Light'),
                    icon: Icon(Icons.light_mode_outlined),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Dark'),
                    icon: Icon(Icons.dark_mode_outlined),
                  ),
                ],
                selected: {
                  ThemeModeScope.of(context).themeMode == ThemeMode.dark
                      ? ThemeMode.dark
                      : ThemeMode.light,
                },
                onSelectionChanged: (selection) =>
                    ThemeModeScope.of(context).onChanged(selection.first),
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatar(name: name, path: p.avatarPath, radius: 32),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: theme.textTheme.titleLarge),
                            Text(email ?? '—', style: TextStyle(color: muted)),
                          ],
                        ),
                      ),
                      if (onSaveProfile != null)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                          ),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ProfileScreen(
                                profile: p,
                                email: email,
                                onSave: onSaveProfile!,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.edit, size: 18),
                          label: const Text('Edit'),
                        ),
                    ],
                  ),
                  if (p.style != null ||
                      p.experience != null ||
                      p.markets.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (p.style != null) Chip(label: Text(p.style!)),
                        if (p.experience != null)
                          Chip(label: Text(p.experience!)),
                        for (final m in p.markets) Chip(label: Text(m)),
                      ],
                    ),
                  ],
                  if (p.bio.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(p.bio, style: TextStyle(color: muted)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            ListenableBuilder(
              listenable: store,
              builder: (context, _) {
                final cur = store.currency;
                final pl = store.tradingProfit;
                return AppCard(
                  title: a == null ? 'Balance' : '${a.name} · balance',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatCurrency(store.currentBalance, cur),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Trading result ${formatMoney(pl, cur)}',
                        style: TextStyle(
                          color: pl == 0
                              ? muted
                              : (pl > 0 ? AppTheme.profit : AppTheme.loss),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => FundsScreen(store: store),
                              ),
                            ),
                            icon: const Icon(
                              Icons.account_balance_wallet_outlined,
                            ),
                            label: const Text('Balance & funds'),
                          ),
                          if (accounts != null)
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 44),
                              ),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      AccountsScreen(controller: accounts!),
                                ),
                              ),
                              icon: const Icon(Icons.swap_horiz),
                              label: Text(
                                'Accounts (${accounts!.accounts.length})',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            AppCard(
              title: 'Security',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onChangePassword != null) ...[
                    OutlinedButton.icon(
                      onPressed: () => _changePassword(context),
                      icon: const Icon(Icons.lock_reset),
                      label: const Text('Email me a password reset link'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  OutlinedButton.icon(
                    onPressed: onSignOut,
                    icon: const Icon(Icons.logout),
                    label: const Text('Sign out'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Hangs Trading Journal is a journaling and analysis tool. It does not '
              'provide financial advice, and trading carries a risk of loss.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );

    if (embedded) return SafeArea(child: content);
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: content,
    );
  }
}
