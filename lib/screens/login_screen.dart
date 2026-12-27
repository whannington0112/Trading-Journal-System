import 'package:material_ui/material_ui.dart';

import '../data/auth_service.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';

enum AuthMode { signIn, signUp, forgot }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _auth = AuthService();
  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  AuthMode _mode = AuthMode.signIn;
  bool _busy = false;
  bool _hide = true;
  bool _agreed = false;
  bool _isError = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _setMode(AuthMode m) {
    setState(() {
      _mode = m;
      _message = null;
      _formKey = GlobalKey<FormState>(); // clears stale error text
    });
  }

  void _info(String text) => setState(() {
    _isError = false;
    _message = text;
  });

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isError = true;
          _message = friendlyAuthError(e);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_mode == AuthMode.signUp && !_agreed) {
      setState(() {
        _isError = true;
        _message =
            'Please tick the box to confirm you understand the note below.';
      });
      return;
    }
    await _run(() async {
      switch (_mode) {
        case AuthMode.signIn:
          await _auth.signIn(email: _email.text, password: _password.text);
        case AuthMode.signUp:
          final signedIn = await _auth.signUp(
            name: _name.text,
            email: _email.text,
            password: _password.text,
          );
          if (!signedIn && mounted) {
            final email = _email.text.trim();
            _setMode(AuthMode.signIn);
            _info(
              'We sent a confirmation link to $email. Open it, then sign in.',
            );
          }
        case AuthMode.forgot:
          await _auth.sendPasswordReset(_email.text);
          if (mounted) {
            _info(
              'If an account exists for that email, a reset link is on its way.',
            );
          }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, c) {
          final form = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _buildForm(context),
          );
          final formArea = SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: form,
              ),
            ),
          );
          if (c.maxWidth < 900) return formArea;
          return Row(
            children: [
              const Expanded(flex: 5, child: _BrandPanel()),
              Expanded(flex: 4, child: formArea),
            ],
          );
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final signUp = _mode == AuthMode.signUp;
    final forgot = _mode == AuthMode.forgot;

    final title = switch (_mode) {
      AuthMode.signIn => 'Welcome back',
      AuthMode.signUp => 'Create your account',
      AuthMode.forgot => 'Reset your password',
    };
    final subtitle = switch (_mode) {
      AuthMode.signIn => 'Sign in to your trading journal',
      AuthMode.signUp => 'Start tracking your trades like a professional',
      AuthMode.forgot => "Enter your email and we'll send you a reset link",
    };

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.show_chart,
                color: theme.colorScheme.primary,
                size: 32,
              ),
              const SizedBox(width: 8),
              Text('Hangs Trading Journal', style: theme.textTheme.titleLarge),
            ],
          ),
          const SizedBox(height: 28),
          Text(title, style: theme.textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 28),
          if (signUp) ...[
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: validateName,
            ),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: validateEmail,
          ),
          if (!forgot) ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: _hide,
              autofillHints: [
                signUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
              onChanged: signUp ? (_) => setState(() {}) : null,
              validator: signUp
                  ? validatePassword
                  : (v) => (v ?? '').isEmpty ? 'Enter your password' : null,
              onFieldSubmitted: (_) => _busy ? null : _submit(),
            ),
          ],
          if (signUp) ...[
            const SizedBox(height: 8),
            _StrengthMeter(_password.text),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirm,
              obscureText: _hide,
              decoration: const InputDecoration(
                labelText: 'Confirm password',
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (v) =>
                  v == _password.text ? null : 'Passwords do not match',
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _agreed,
              onChanged: (v) => setState(() => _agreed = v ?? false),
              title: Text(
                'I understand this app is a journaling and analysis tool. '
                'It does not provide financial advice, and trading carries '
                'a risk of loss.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          if (_mode == AuthMode.signIn)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy ? null : () => _setMode(AuthMode.forgot),
                child: const Text('Forgot password?'),
              ),
            ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    (_isError
                            ? theme.colorScheme.error
                            : theme.colorScheme.primary)
                        .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _isError ? Icons.error_outline : Icons.check_circle_outline,
                    size: 20,
                    color: _isError
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_message!)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(switch (_mode) {
                    AuthMode.signIn => 'Sign in',
                    AuthMode.signUp => 'Create account',
                    AuthMode.forgot => 'Send reset link',
                  }),
          ),
          if (!forgot) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('or', style: theme.textTheme.bodySmall),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _run(_auth.signInWithGoogle),
              icon: const Icon(Icons.g_mobiledata, size: 30),
              label: const Text('Continue with Google'),
            ),
          ],
          const SizedBox(height: 16),
          switch (_mode) {
            AuthMode.signIn => TextButton(
              onPressed: _busy ? null : () => _setMode(AuthMode.signUp),
              child: const Text('New here? Create an account'),
            ),
            AuthMode.signUp => TextButton(
              onPressed: _busy ? null : () => _setMode(AuthMode.signIn),
              child: const Text('Already have an account? Sign in'),
            ),
            AuthMode.forgot => TextButton(
              onPressed: _busy ? null : () => _setMode(AuthMode.signIn),
              child: const Text('Back to sign in'),
            ),
          },
        ],
      ),
    );
  }
}

class _StrengthMeter extends StatelessWidget {
  const _StrengthMeter(this.password);

  final String password;

  @override
  Widget build(BuildContext context) {
    final score = passwordStrength(password);
    const labels = ['Too short', 'Weak', 'Fair', 'Good', 'Strong', 'Excellent'];
    final color = score <= 1
        ? AppTheme.loss
        : score <= 2
        ? Colors.orange
        : AppTheme.profit;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: password.isEmpty ? 0 : score / 5,
              minHeight: 6,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          password.isEmpty ? '' : labels[score],
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    Widget point(IconData icon, String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.brandTeal, AppTheme.brandDark],
        ),
      ),
      padding: const EdgeInsets.all(56),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Trade with a plan.\nReview with proof.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 40),
              point(
                Icons.shield_outlined,
                'Know your risk',
                'Exact position sizing with spread and commission built in.',
              ),
              point(
                Icons.insights,
                'See your edge',
                'Win rate, expectancy, R-multiples, and drawdown.',
              ),
              point(
                Icons.lock_outline,
                'Private by design',
                'Your journal is visible only to you.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
