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
}

class SupabaseAuthService implements AuthService {
  const SupabaseAuthService(this._auth);

  final supabase.GoTrueClient _auth;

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

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on supabase.AuthException catch (e) {
      throw AuthFailure(e.message);
    } catch (_) {
      throw const AuthFailure(
        'Couldn’t reach the server. Check your connection and try again.',
      );
    }
  }
}
