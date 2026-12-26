import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../core/widgets/dialogs.dart';

/// Email + password authentication through Supabase Auth.
///
/// The session is persisted by supabase_flutter, so a signed-in student can
/// open the app offline; the token refreshes when the connection returns.
class AuthService extends ChangeNotifier {
  AuthService(this._auth) {
    _sub = _auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) recovering = true;
      if (state.event == AuthChangeEvent.signedOut) recovering = false;
      notifyListeners();
    });
  }

  /// True after the student opened a reset-password link: they are signed in
  /// with a recovery session and must choose a new password first.
  bool recovering = false;

  final GoTrueClient _auth;
  late final StreamSubscription<AuthState> _sub;

  User? get user => _auth.currentUser;
  bool get signedIn => user != null;
  String? get userId => user?.id;
  String get email => user?.email ?? '';

  Future<void> signIn(String email, String password) async {
    _validate(email, password, signingUp: false);
    try {
      await _auth.signInWithPassword(email: email.trim(), password: password);
    } on AuthException catch (e) {
      throw UserError(_message(e));
    } catch (e) {
      throw UserError(_network(e));
    }
  }

  /// Returns true when the account is active immediately, false when the
  /// project requires email confirmation first.
  Future<bool> signUp(String name, String email, String password) async {
    if (name.trim().isEmpty) throw const UserError('Please enter your name.');
    _validate(email, password, signingUp: true);
    try {
      final res = await _auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': name.trim()},
        emailRedirectTo: Env.authRedirect,
      );
      return res.session != null;
    } on AuthException catch (e) {
      throw UserError(_message(e));
    } catch (e) {
      throw UserError(_network(e));
    }
  }

  Future<void> resetPassword(String email) async {
    if (!_emailOk(email)) throw const UserError('Enter a valid email address.');
    try {
      await _auth.resetPasswordForEmail(email.trim(), redirectTo: Env.authRedirect);
    } on AuthException catch (e) {
      throw UserError(_message(e));
    } catch (e) {
      throw UserError(_network(e));
    }
  }

  Future<void> setNewPassword(String password) async {
    if (password.length < 8) throw const UserError('Use a password of at least 8 characters.');
    try {
      await _auth.updateUser(UserAttributes(password: password));
    } on AuthException catch (e) {
      throw UserError(_message(e));
    } catch (e) {
      throw UserError(_network(e));
    }
    recovering = false;
    notifyListeners();
  }

  /// Adopts a session the background feed check refreshed while the app was
  /// paused, so the stale in-memory refresh token is never reused. Then
  /// restarts token refresh (supabase_flutter's own resume hook is off).
  Future<void> adoptStoredSession(String storageKey) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.reload(); // written by another isolate
      final raw = sp.getString(storageKey);
      final current = _auth.currentSession;
      if (raw != null && current != null && (jsonDecode(raw) as Map)['refresh_token'] != current.refreshToken) {
        await _auth.recoverSession(raw);
      }
    } catch (e) {
      debugPrint('adoptStoredSession: $e');
    } finally {
      _auth.startAutoRefresh();
    }
  }

  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (_) {
      // Offline: clear the local session anyway.
      await _auth.signOut(scope: SignOutScope.local);
    }
  }

  static bool _emailOk(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e.trim());

  static void _validate(String email, String password, {required bool signingUp}) {
    if (!_emailOk(email)) throw const UserError('Enter a valid email address.');
    if (password.isEmpty) throw const UserError('Enter your password.');
    if (signingUp && password.length < 8) throw const UserError('Use a password of at least 8 characters.');
  }

  static String _message(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Incorrect email or password.';
    if (m.contains('already registered') || m.contains('already been registered')) {
      return 'An account with this email already exists. Sign in instead.';
    }
    if (m.contains('email not confirmed')) return 'Confirm your email address, then sign in.';
    if (m.contains('rate limit') || e.statusCode == '429') return 'Too many attempts. Please wait and try again.';
    if (m.contains('password')) return e.message;
    return e.message;
  }

  static String _network(Object e) => 'Could not reach UniVerse. Check your connection and try again.';

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
