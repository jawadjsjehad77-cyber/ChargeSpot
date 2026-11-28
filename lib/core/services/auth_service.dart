import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  SupabaseClient get _auth => Supabase.instance.client;

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _auth.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': name.trim()},
    );

    // Supabase returns an empty identities list for an email that already
    // belongs to an account, rather than creating another account.
    final identities = response.user?.identities;
    return identities == null || identities.isNotEmpty;
  }

  Future<void> verifySignupOtp({
    required String email,
    required String token,
  }) async {
    await _auth.auth.verifyOTP(
      email: email.trim(),
      token: token.trim(),
      type: OtpType.signup,
    );
  }

  Future<void> signIn({required String email, required String password}) async {
    await _auth.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> resendSignupOtp(String email) async {
    await _auth.auth.resend(type: OtpType.signup, email: email.trim());
  }

  Future<void> resetPassword(String email) async {
    await _auth.auth.resetPasswordForEmail(email.trim());
  }
}
