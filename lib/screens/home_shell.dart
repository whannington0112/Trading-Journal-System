import 'package:material_ui/material_ui.dart';

import '../data/accounts_controller.dart';
import '../data/trade_store.dart';
import '../models/account.dart';
import '../models/user_profile.dart';
import '../widgets/media_widgets.dart';
import 'calculators_screen.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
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
  });

  final TradeStore store;
  final Account? account;
  final AccountsController? accounts;
  final String? email;
  final UserProfile? profile;
  final VoidCallback? onSignOut;
  final Future<void> Function()? onChangePassword;
  final Future<void> Function(UserProfile profile)? onSaveProfile;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// null = follow the screen width, otherwise the user's choice.
  bool? _extended;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final profile = widget.profile;
    final pages = IndexedStack(
      index: _index,
      children: [
        DashboardScreen(store: store, onAddTrade: () => setState(() => _index = 1)),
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
        ),
      ],
    );

    return LayoutBuilder(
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

        final extended = _extended ?? width >= 1200;
        final scheme = Theme.of(context).colorScheme;
        final name = (profile?.name ?? '').isEmpty ? 'Trader' : profile!.name;

        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                extended: extended,
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      IconButton(
                        tooltip: extended ? 'Collapse sidebar' : 'Expand sidebar',
                        icon: Icon(extended ? Icons.menu_open : Icons.menu),
                        onPressed: () => setState(() => _extended = !extended),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.show_chart, color: scheme.primary, size: 30),
                          if (extended) ...[
                            const SizedBox(width: 10),
                            Text(
                              'Trade Journal',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                destinations: [
                  for (final d in _dests)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: Text(d.label),
                    ),
                ],
                trailing: Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _index = 3),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: extended
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    UserAvatar(name: name, path: profile?.avatarPath, radius: 18),
                                    const SizedBox(width: 10),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 130),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontWeight: FontWeight.w700)),
                                          Text(
                                            widget.account?.name ?? '',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context).textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              : UserAvatar(name: name, path: profile?.avatarPath, radius: 18),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: pages),
            ],
          ),
        );
      },
    );
  }
}