import 'package:material_ui/material_ui.dart';

import '../brand/brand.dart';
import '../data/accounts_controller.dart';
import '../data/app_settings.dart';
import '../data/trade_store.dart';
import '../models/account.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/brand_mark.dart';
import '../widgets/media_widgets.dart';
import 'calculators_screen.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
import 'trade_actions.dart';
import 'trades_screen.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _dests = [
  _Dest('Dashboard', Icons.dashboard_outlined, Icons.dashboard),
  _Dest('Journal', Icons.menu_book_outlined, Icons.menu_book),
  _Dest('Calculators', Icons.calculate_outlined, Icons.calculate),
  _Dest('Account', Icons.person_outline, Icons.person),
];

class HomeShell extends StatefulWidget {
  const HomeShell({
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

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final profile = widget.profile;

    final pages = IndexedStack(
      index: _index,
      children: [
        DashboardScreen(
          store: store,
          userName: profile?.name,
          onAddTrade: () => openTradeForm(context, store),
        ),
        TradesScreen(store: store),
        ListenableBuilder(
          listenable: store,
          builder: (context, _) => CalculatorsScreen(
            key: ValueKey(store.loading),
            currency: store.currency,
            balance: store.currentBalance,
          ),
        ),
        SettingsScreen(
          store: store,
          account: widget.account,
          accounts: widget.accounts,
          email: widget.email,
          profile: profile,
          onSignOut: widget.onSignOut,
          onChangePassword: widget.onChangePassword,
          onSaveProfile: widget.onSaveProfile,
          onDeleteAccount: widget.onDeleteAccount,
        ),
      ],
    );

    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (width < 900) {
            return Scaffold(
              body: pages,
              bottomNavigationBar: NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                destinations: [
                  for (final d in _dests)
                    NavigationDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: d.label,
                    ),
                ],
              ),
            );
          }
          final extended =
              AppSettings.instance.sidebarExtended ?? width >= 1200;
          return Scaffold(
            body: Row(
              children: [
                _Sidebar(
                  extended: extended,
                  index: _index,
                  store: store,
                  profile: profile,
                  onSelect: (i) => setState(() => _index = i),
                  onToggle: () =>
                      AppSettings.instance.setSidebarExtended(!extended),
                  onLogTrade: () => openTradeForm(context, store),
                ),
                Expanded(child: pages),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.extended,
    required this.index,
    required this.store,
    required this.profile,
    required this.onSelect,
    required this.onToggle,
    required this.onLogTrade,
  });

  final bool extended;
  final int index;
  final TradeStore store;
  final UserProfile? profile;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggle;
  final VoidCallback onLogTrade;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rawName = (profile?.name ?? '').trim();
    final name = rawName.isEmpty ? 'Trader' : rawName;

    return Container(
      width: extended ? 268 : 84,
      decoration: BoxDecoration(
        color: AppTheme.card(context),
        border: Border(right: BorderSide(color: AppTheme.line(context))),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                extended ? 20 : 0,
                20,
                extended ? 8 : 0,
                12,
              ),
              child: extended
                  ? Row(
                      children: [
                        const BrandMark(size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            Brand.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Collapse sidebar',
                          icon: const Icon(Icons.menu_open),
                          onPressed: onToggle,
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        const BrandMark(size: 38),
                        const SizedBox(height: 8),
                        IconButton(
                          tooltip: 'Expand sidebar',
                          icon: const Icon(Icons.menu),
                          onPressed: onToggle,
                        ),
                      ],
                    ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: extended ? 16 : 0,
                vertical: 8,
              ),
              child: extended
                  ? FilledButton.icon(
                      onPressed: onLogTrade,
                      icon: const Icon(Icons.add),
                      label: const Text('Log trade'),
                    )
                  : Center(
                      child: IconButton.filled(
                        tooltip: 'Log trade',
                        onPressed: onLogTrade,
                        icon: const Icon(Icons.add),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _dests.length; i++)
              _NavTile(
                dest: _dests[i],
                selected: i == index,
                extended: extended,
                onTap: () => onSelect(i),
              ),
            const Spacer(),
            Padding(
              padding: EdgeInsets.all(extended ? 12 : 8),
              child: Material(
                color: scheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onSelect(3),
                  child: Padding(
                    padding: EdgeInsets.all(extended ? 12 : 8),
                    child: extended
                        ? Row(
                            children: [
                              UserAvatar(
                                name: name,
                                path: profile?.avatarPath,
                                radius: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    ListenableBuilder(
                                      listenable: store,
                                      builder: (context, _) => Text(
                                        formatCurrency(
                                          store.currentBalance,
                                          store.currency,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.numeric(
                                          theme.textTheme.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          )
                        : Center(
                            child: UserAvatar(
                              name: name,
                              path: profile?.avatarPath,
                              radius: 18,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.dest,
    required this.selected,
    required this.extended,
    required this.onTap,
  });

  final _Dest dest;
  final bool selected;
  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Tooltip(
      message: extended ? '' : dest.label,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: extended ? 12 : 14,
          vertical: 2,
        ),
        child: Material(
          color: selected
              ? scheme.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: extended ? 14 : 0,
                vertical: 13,
              ),
              child: Row(
                mainAxisAlignment: extended
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  Icon(selected ? dest.selectedIcon : dest.icon, color: color),
                  if (extended) ...[
                    const SizedBox(width: 14),
                    Text(
                      dest.label,
                      style: TextStyle(
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: selected ? scheme.primary : scheme.onSurface,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
