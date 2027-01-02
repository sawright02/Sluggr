import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

class AppUser {
  const AppUser({required this.id, required this.email});

  final String id;
  final String email;

  @override
  bool operator ==(Object other) =>
      other is AppUser && other.id == id && other.email == email;

  @override
  int get hashCode => Object.hash(id, email);
}

/// A sign-in problem to show to the user as is.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

enum SignUpResult {
  signedIn,

  /// The account needs confirming from a link sent by email first.
  confirmEmail,
}

abstract interface class AuthService {
  AppUser? get currentUser;

  /// Emits whenever the user signs in or out.
  Stream<AppUser?> get userChanges;

  /// Throws [AuthFailure].
  Future<void> signIn({required String email, required String password});

  /// Throws [AuthFailure].
  Future<SignUpResult> signUp({
    required String email,
    required String password,
  });

  Future<void> signOut();

  /// Emails [email] a link that signs the user in to choose a new password.
  /// Says nothing about whether the account exists. Throws [AuthFailure].
  Future<void> sendPasswordReset(String email);

  /// Emits when the user arrives from a password reset link, signed in and
  /// needing a new password.
  Stream<void> get passwordRecoveries;

  /// Sets the signed-in user's password. Throws [AuthFailure].
  Future<void> updatePassword(String password);

  /// Deletes the signed-in user's account and collections for good, if
  /// [password] is theirs. Sign out afterwards. Throws [AuthFailure].
  Future<void> deleteAccount({required String password});
}

class SupabaseAuthService implements AuthService {
  const SupabaseAuthService(this._client);

  final supabase.SupabaseClient _client;

  supabase.GoTrueClient get _auth => _client.auth;

  static AppUser? _toAppUser(supabase.User? user) =>
      user == null ? null : AppUser(id: user.id, email: user.email ?? '');

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Stream<AppUser?> get userChanges =>
      _auth.onAuthStateChange.map((state) => _toAppUser(state.session?.user));

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() => _auth.signInWithPassword(email: email, password: password));

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
  }) async {
    final response = await _guard(
      () => _auth.signUp(email: email, password: password),
    );
    return response.session == null
        ? SignUpResult.confirmEmail
        : SignUpResult.signedIn;
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> sendPasswordReset(String email) => _guard(
    () => _auth.resetPasswordForEmail(email, redirectTo: _resetRedirect()),
  );

  /// On the web, back to this site. Elsewhere, the project's Site URL until
  /// the mobile apps can open links.
  static String? _resetRedirect() => kIsWeb ? '${Uri.base.origin}/' : null;

  @override
  Stream<void> get passwordRecoveries => _auth.onAuthStateChange.where(
    (state) => state.event == supabase.AuthChangeEvent.passwordRecovery,
  );

  @override
  Future<void> updatePassword(String password) => _guard(
    () => _auth.updateUser(supabase.UserAttributes(password: password)),
  );

  @override
  Future<void> deleteAccount({required String password}) => _guard(() async {
    final email = _auth.currentUser?.email;
    if (email == null) throw const AuthFailure('Sign in again first.');
    // Someone else holding the phone shouldn't be able to do this.
    try {
      await _auth.signInWithPassword(email: email, password: password);
    } on supabase.AuthException catch (e) {
      if (e.code != 'invalid_credentials') rethrow;
      throw const AuthFailure('That password isn’t right.');
    }
    try {
      await _client.functions.invoke('delete-account');
    } on supabase.FunctionException {
      throw const AuthFailure(
        'Couldn’t delete your account. Try again in a moment.',
      );
    }
  });

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on supabase.AuthException catch (e) {
      throw AuthFailure(e.message);
    } on AuthFailure {
      rethrow;
    } catch (_) {
      throw const AuthFailure(
        'Couldn’t reach the server. Check your connection and try again.',
      );
    }
  }
}
