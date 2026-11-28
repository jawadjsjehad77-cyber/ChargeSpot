import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  SupabaseClient get _auth => Supabase.instance.client;
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    await _auth.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': name.trim()},
    );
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
