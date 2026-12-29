import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Deep link used on phones for email links and Google sign-in. On the web
/// the Site URL from the Supabase dashboard is used instead.
const _mobileRedirect = 'tradejournal://login-callback/';

String friendlyAuthError(Object e) {
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Incorrect email or password.';
    if (m.contains('not confirmed')) {
      return 'Please confirm your email first. Check your inbox and spam folder.';
    }
    if (m.contains('already registered') ||
        m.contains('already been registered')) {
      return 'An account with this email already exists. Try signing in.';
    }
    if (m.contains('rate limit') || e.statusCode == '429') {
      return 'Too many attempts. Please wait a few minutes and try again.';
    }
    if (m.contains('same password') || m.contains('different from the old')) {
      return 'Choose a password different from your current one.';
    }
    return e.message;
  }
  return 'Could not reach the server. Check your connection and try again.';
}

class AuthService {
  GoTrueClient get _auth => Supabase.instance.client.auth;

  String? get _redirect => kIsWeb ? Uri.base.origin : _mobileRedirect;

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithPassword(email: email.trim(), password: password);
  }

  /// Returns true if the user is signed in straight away (email
  /// confirmation switched off), false if they must confirm by email first.
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await _auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': name.trim()},
      emailRedirectTo: _redirect,
    );
    return res.session != null;
  }

  Future<void> sendPasswordReset(String email) async {
    await _auth.resetPasswordForEmail(email.trim(), redirectTo: _redirect);
  }

  Future<void> updateProfile(Map<String, dynamic> data) async {
    await _auth.updateUser(UserAttributes(data: data));
  }

  Future<void> updatePassword(String newPassword) async {
    await _auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> signInWithGoogle() async {
    final launched = await _auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: _redirect,
      authScreenLaunchMode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
    );
    if (!launched) {
      throw const AuthException(
        'Google sign-in could not be opened. Check your browser or app settings.',
      );
    }
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> deleteAccount() async {
    await Supabase.instance.client.functions.invoke('delete-account');
    await _auth.signOut(scope: SignOutScope.local);
  }
}
