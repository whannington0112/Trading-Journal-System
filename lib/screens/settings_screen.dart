import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../brand/brand.dart';
import '../data/accounts_controller.dart';
import '../data/app_settings.dart';
import '../data/trade_store.dart';
import '../models/account.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/media_widgets.dart';
import '../widgets/page_scaffold.dart';
import 'accounts_screen.dart';
import 'funds_screen.dart';
import 'profile_screen.dart';
import 'tools_card.dart';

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
    this.onDeleteAccount,
  });

  final TradeStore store;
  final Account? account;
  final AccountsController? accounts;
  final String? email;
  final UserProfile? profile;
  final VoidCallback? onSignOut;
  final Future<void> Function()? onChangePassword;
  final Future<void> Function(UserProfile profile)? onSaveProfile;
  final Future<void> Function()? onDeleteAccount;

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

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  Future<void> _deleteAccount(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete account and data?'),
        content: const Text(
          'This permanently deletes your authenticated account, trading '
          'accounts, trades, funds history and uploaded images. This cannot '
          'be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await onDeleteAccount!();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not delete your account. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final a = account;
    final p = profile ?? const UserProfile();
    final name = p.name.isEmpty ? 'Trader' : p.name;
    const gap = SizedBox(height: 16);

    final links = <(IconData, String, String)>[
      if (Brand.privacyUrl.isNotEmpty)
        (Icons.privacy_tip_outlined, 'Privacy policy', Brand.privacyUrl),
      if (Brand.termsUrl.isNotEmpty)
        (Icons.description_outlined, 'Terms of use', Brand.termsUrl),
      if (Brand.supportEmail.isNotEmpty)
        (Icons.mail_outline, 'Contact support', 'mailto:${Brand.supportEmail}'),
      if (Brand.accountDeletionUrl.isNotEmpty)
        (
          Icons.delete_forever_outlined,
          'Delete account / data request',
          Brand.accountDeletionUrl,
        ),
    ];

    return PageScaffold(
      title: 'Account',
      subtitle: 'Profile, balance and settings',
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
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
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge,
                              ),
                              Text(
                                email ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: muted),
                              ),
                            ],
                          ),
                        ),
                        if (onSaveProfile != null)
                          IconButton.filledTonal(
                            tooltip: 'Edit profile',
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ProfileScreen(
                                  profile: p,
                                  email: email,
                                  onSave: onSaveProfile!,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                      ],
                    ),
                    if (p.style != null ||
                        p.experience != null ||
                        p.markets.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (p.style != null) Chip(label: Text(p.style!)),
                          if (p.experience != null)
                            Chip(label: Text(p.experience!)),
                          for (final m in p.markets) Chip(label: Text(m)),
                        ],
                      ),
                    ],
                    if (p.bio.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(p.bio, style: TextStyle(color: muted)),
                    ],
                  ],
                ),
              ),
              gap,
              ListenableBuilder(
                listenable: store,
                builder: (context, _) {
                  final cur = store.currency;
                  final pl = store.tradingProfit;
                  return AppCard(
                    title: a?.name ?? 'Balance',
                    subtitle: a == null || a.broker.isEmpty ? null : a.broker,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatCurrency(store.currentBalance, cur),
                            style: AppTheme.numeric(
                              theme.textTheme.displaySmall,
                            ),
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
              gap,
              const ToolsCard(),
              gap,
              AppCard(
                title: 'Appearance',
                child: ListenableBuilder(
                  listenable: AppSettings.instance,
                  builder: (context, _) => SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('System'),
                        icon: Icon(Icons.brightness_auto),
                      ),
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
                    selected: {AppSettings.instance.themeMode},
                    onSelectionChanged: (s) =>
                        AppSettings.instance.setThemeMode(s.first),
                  ),
                ),
              ),
              gap,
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
                    if (onDeleteAccount != null) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: theme.colorScheme.error,
                        ),
                        onPressed: () => _deleteAccount(context),
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: const Text('Delete account and data'),
                      ),
                    ],
                  ],
                ),
              ),
              gap,
              AppCard(
                title: 'About',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Brand.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const _VersionText(),
                    for (final l in links)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(l.$1),
                        title: Text(l.$2),
                        trailing: const Icon(Icons.open_in_new, size: 18),
                        onTap: () => _open(l.$3),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      'This app is a journaling and analysis tool. It does not '
                      'provide financial advice, and trading carries a risk of loss.',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VersionText extends StatefulWidget {
  const _VersionText();

  @override
  State<_VersionText> createState() => _VersionTextState();
}

class _VersionTextState extends State<_VersionText> {
  late final Future<PackageInfo> _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: _info,
      builder: (context, s) {
        final i = s.data;
        if (i == null) return const SizedBox(height: 4);
        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            'Version ${i.version} (${i.buildNumber})',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }
}
