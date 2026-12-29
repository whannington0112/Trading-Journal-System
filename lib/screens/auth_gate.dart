import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/brand_mark.dart';
import '../data/accounts_controller.dart';
import '../data/auth_service.dart';
import '../data/supabase_repositories.dart';
import '../data/trade_store.dart';
import '../data/workspace.dart';
import '../models/account.dart';
import '../models/user_profile.dart';
import '../widgets/error_state.dart';
import 'account_setup_screen.dart';
import 'home_shell.dart';
import 'login_screen.dart';
import 'reset_password_screen.dart';

/// Signed out -> login. Password recovery -> reset screen.
/// Signed in -> load accounts -> home.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _sub;
  bool _recovering = false;

  @override
  void initState() {
    super.initState();
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
      setState(() {
        if (state.event == AuthChangeEvent.passwordRecovery) _recovering = true;
        if (state.event == AuthChangeEvent.signedOut) _recovering = false;
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) return const LoginScreen();
    if (_recovering) {
      return ResetPasswordScreen(
        onDone: () => setState(() => _recovering = false),
      );
    }
    final user = session.user;
    return AppLoader(
      key: ValueKey(user.id),
      email: user.email,
      profile: UserProfile.fromMetadata(user.userMetadata, email: user.email),
    );
  }
}

class AppLoader extends StatefulWidget {
  const AppLoader({super.key, this.email, required this.profile});

  final String? email;
  final UserProfile profile;

  @override
  State<AppLoader> createState() => _AppLoaderState();
}

class _AppLoaderState extends State<AppLoader> {
  late final AccountsController _controller = AccountsController(
    SupabaseAccountRepository(),
  )..load();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        if (_controller.loading) {
          return const BrandSplash();
        }
        if (_controller.error != null) {
          return Scaffold(
            body: ErrorState(
              message: _controller.error!,
              onRetry: _controller.load,
            ),
          );
        }
        final active = _controller.active;
        if (active == null) {
          return AccountSetupScreen(controller: _controller, firstRun: true);
        }
        return SignedInHome(
          key: ValueKey(active.id),
          account: active,
          accounts: _controller,
          email: widget.email,
          profile: widget.profile,
        );
      },
    );
  }
}

class SignedInHome extends StatefulWidget {
  const SignedInHome({
    super.key,
    required this.account,
    required this.accounts,
    required this.profile,
    this.email,
  });

  final Account account;
  final AccountsController accounts;
  final UserProfile profile;
  final String? email;

  @override
  State<SignedInHome> createState() => _SignedInHomeState();
}

class _SignedInHomeState extends State<SignedInHome> {
  final _auth = AuthService();

  late final TradeStore _store = TradeStore(
    repository: SupabaseTradeRepository(),
    flows: SupabaseCashFlowRepository(),
    accountId: widget.account.id,
    currency: widget.account.currency,
    startingBalance: widget.account.startingBalance,
  );

  late final Workspace _workspace = Workspace(
    accountId: widget.account.id,
    trades: _store,
  );

  @override
  void initState() {
    super.initState();
    _store.load();
    Workspace.current = _workspace;
    _workspace.load();
  }

  @override
  void didUpdateWidget(SignedInHome old) {
    super.didUpdateWidget(old);
    _store.startingBalance = widget.account.startingBalance;
  }

  @override
  void dispose() {
    _workspace.dispose();
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HomeShell(
      store: _store,
      account: widget.account,
      accounts: widget.accounts,
      email: widget.email,
      profile: widget.profile,
      onSignOut: _auth.signOut,
      onDeleteAccount: _auth.deleteAccount,
      onSaveProfile: (p) => _auth.updateProfile(p.toMetadata()),
      onChangePassword: () async {
        final email = widget.email;
        if (email != null) await _auth.sendPasswordReset(email);
      },
    );
  }
}
