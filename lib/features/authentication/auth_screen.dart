// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/app_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators/input_validators.dart';
import '../../core/widgets/app_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onAuthenticated});
  final Future<void> Function() onAuthenticated;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _otp = TextEditingController();
  bool _hidePassword = true;
  bool _busy = false;
  bool _creating = false;
  bool _awaitingOtp = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _otp.dispose();
    super.dispose();
  }

  void _message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on AuthException catch (e) {
      if (mounted) _message(e.message);
    } catch (e) {
      if (mounted) _message('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = AuthService();
    if (_creating) {
      await _run(() async {
        final accountCreated = await auth.signUp(
          name: _name.text,
          email: _email.text,
          password: _password.text,
        );
        if (!accountCreated) {
          if (mounted) setState(() => _creating = false);
          if (mounted) {
            _message('An account with this email already exists. Please sign in instead.');
          }
          return;
        }
        _otp.clear();
        if (mounted) setState(() => _awaitingOtp = true);
        if (mounted) _message('We sent a 6-digit verification code to your email.');
      });
    } else {
      await _run(() async {
        await auth.signIn(email: _email.text, password: _password.text);
        await widget.onAuthenticated();
      });
    }
  }

  Future<void> _verify() => _run(() async {
    await AuthService().verifySignupOtp(email: _email.text, token: _otp.text);
    await AppRepository().saveProfile(_name.text.trim());
    await widget.onAuthenticated();
  });

  Future<void> _forgotPassword() async {
    if (_email.text.trim().isEmpty) {
      _message('Enter your email address first.');
      return;
    }
    await _run(() async {
      await AuthService().resetPassword(_email.text);
      if (mounted) _message('Password reset instructions sent.');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.navy,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          const Expanded(
            flex: 3,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BrandLogo(light: true),
                  SizedBox(height: 12),
                  Text(
                    'Charge smarter. Drive farther.',
                    style: TextStyle(color: Color(0xFFAAB9C2)),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 7,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
              decoration: const BoxDecoration(
                color: AppTheme.bg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Form(
                key: _formKey,
                child: ListView(
                  children: [
                    Text(
                      _awaitingOtp
                          ? 'Verify your email'
                          : (_creating ? 'Create account' : 'Welcome back'),
                      style: const TextStyle(
                        color: AppTheme.navy,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _awaitingOtp
                          ? 'Enter the verification code sent to ${_email.text}.'
                          : 'Sign in to find EV charging stations across Saudi Arabia.',
                      style: const TextStyle(color: AppTheme.muted),
                    ),
                    const SizedBox(height: 22),
                    if (_awaitingOtp) ...[
                      TextFormField(
                        controller: _otp,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        maxLength: 6,
                        decoration: const InputDecoration(
                          labelText: '6-digit email verification code',
                          prefixIcon: Icon(Icons.verified_outlined, size: 24),
                          counterText: '',
                        ),
                        validator: (v) =>
                            (v == null || !RegExp(r'^\\d{6}
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _busy ? null : _verify,
                          child: Text(_busy ? 'Please wait…' : 'Verify email'),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                () =>
                                    AuthService().resendSignupOtp(_email.text),
                              ),
                        child: const Text('Resend code'),
                      ),
                    ] else ...[
                      if (_creating) ...[
                        TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'Enter your name'
                              : null,
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          prefixIcon: Icon(Icons.email_outlined, size: 26),
                        ),
                        validator: InputValidators.email,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        obscureText: _hidePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _hidePassword = !_hidePassword),
                            icon: Icon(
                              _hidePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: InputValidators.password,
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Text(
                            _busy
                                ? 'Please wait…'
                                : (_creating ? 'Create account' : 'Sign in'),
                          ),
                        ),
                      ),
                      if (!_creating)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _busy ? null : _forgotPassword,
                            child: const Text('Forgot password?'),
                          ),
                        ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _creating = !_creating),
                        child: Text(
                          _creating
                              ? 'Already have an account? Sign in'
                              : 'New to ChargeSpot? Create an account',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const InfoCard(
                      child: Text(
                        'Your account and personal data are stored securely in your connected Supabase project. Never share your password or verification code.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.muted, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
).hasMatch(v.trim()))
                            ? 'Enter all 6 digits from your email'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _busy ? null : _verify,
                          child: Text(_busy ? 'Please wait…' : 'Verify email'),
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                () =>
                                    AuthService().resendSignupOtp(_email.text),
                              ),
                        child: const Text('Resend code'),
                      ),
                    ] else ...[
                      if (_creating) ...[
                        TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'Enter your name'
                              : null,
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          prefixIcon: Icon(Icons.email_outlined, size: 26),
                        ),
                        validator: InputValidators.email,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        obscureText: _hidePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _hidePassword = !_hidePassword),
                            icon: Icon(
                              _hidePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: InputValidators.password,
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Text(
                            _busy
                                ? 'Please wait…'
                                : (_creating ? 'Create account' : 'Sign in'),
                          ),
                        ),
                      ),
                      if (!_creating)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _busy ? null : _forgotPassword,
                            child: const Text('Forgot password?'),
                          ),
                        ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _creating = !_creating),
                        child: Text(
                          _creating
                              ? 'Already have an account? Sign in'
                              : 'New to ChargeSpot? Create an account',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const InfoCard(
                      child: Text(
                        'Your account and personal data are stored securely in your connected Supabase project. Never share your password or verification code.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.muted, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
