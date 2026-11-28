import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  SupabaseClient get _auth => Supabase.instance.client;

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _auth.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': name.trim()},
    );

    if (response.user?.identities?.isEmpty ?? false) {
      throw AuthException(
        'An account with this email already exists. Please sign in instead.',
      );
    }

    if (response.session == null) {
      throw AuthException(
        'Email confirmation is still enabled in Supabase. Disable Confirm email in Authentication settings, then try again.',
      );
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    await _auth.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> resetPassword(String email) async {
    await _auth.auth.resetPasswordForEmail(email.trim());
  }
}
