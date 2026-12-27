import 'package:material_ui/material_ui.dart';

import '../data/accounts_controller.dart';
import '../data/trade_store.dart';
import '../models/account.dart';
import '../models/user_profile.dart';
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
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final profile = widget.profile;
    final pages = IndexedStack(
      index: _index,
      children: [
        DashboardScreen(
          store: store,
          onAddTrade: () => setState(() => _index = 1),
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
      ],
    );

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        width: 380,
        child: SettingsScreen(
          store: store,
          account: widget.account,
          accounts: widget.accounts,
          email: widget.email,
          profile: profile,
          onSignOut: widget.onSignOut,
          onChangePassword: widget.onChangePassword,
          onSaveProfile: widget.onSaveProfile,
          embedded: true,
        ),
      ),
      body: pages,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          if (i == _dests.length) {
            _scaffoldKey.currentState?.openDrawer();
            return;
          }
          setState(() => _index = i);
        },
        destinations: [
          for (final d in _dests)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
          const NavigationDestination(
            icon: Icon(Icons.more_horiz_outlined),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}
