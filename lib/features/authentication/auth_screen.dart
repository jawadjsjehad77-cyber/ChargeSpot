// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'package:flutter/material.dart';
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
  bool _hidePassword = true;
  bool _busy = false;
  bool _creating = false;
  bool _adminMode = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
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
    if (_adminMode) {
      if (_email.text.trim().toLowerCase() != 'admin@gmail.com') {
        _message('Use the authorized administrator email.');
        return;
      }
      await _run(() async {
        await auth.signIn(email: _email.text, password: _password.text);
        final metadata =
            Supabase.instance.client.auth.currentUser?.appMetadata ?? {};
        if (metadata['role'] != 'admin') {
          await Supabase.instance.client.auth.signOut();
          throw AuthException(
            'This account has not been granted administrator access.',
          );
        }
        await widget.onAuthenticated();
      });
    } else if (_creating) {
      await _run(() async {
        await auth.signUp(
          name: _name.text,
          email: _email.text,
          password: _password.text,
        );
        await AppRepository().saveProfile(_name.text.trim());
        await widget.onAuthenticated();
      });
    } else {
      await _run(() async {
        await auth.signIn(email: _email.text, password: _password.text);
        await widget.onAuthenticated();
      });
    }
  }

  Future<void> _forgotPassword() async {
    if (InputValidators.email(_email.text.trim()) != null) {
      _message('Enter a valid email address first.');
      return;
    }
    await _run(() async {
      await AuthService().resetPassword(_email.text);
      if (mounted) _message('Password reset instructions sent to your email.');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.navy,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            flex: 3,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.rotate(
                    angle: 1.57079632679,
                    child: BrandMark(size: 62),
                  ),
                  const SizedBox(height: 15),
                  SizedBox(
                    width: 48,
                    height: 5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppTheme.green,
                        borderRadius: BorderRadius.all(Radius.circular(99)),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x8862D6A4),
                            blurRadius: 13,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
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
                      _adminMode
                          ? 'Administrator sign in'
                          : (_creating ? 'Create account' : 'Welcome back'),
                      style: const TextStyle(
                        color: AppTheme.navy,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Sign in to find EV charging stations across Saudi Arabia.',
                      style: TextStyle(color: AppTheme.muted),
                    ),
                    const SizedBox(height: 22),
                    if (_creating && !_adminMode) ...[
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
                              : (_adminMode
                                    ? 'Admin sign in'
                                    : (_creating
                                          ? 'Create account'
                                          : 'Sign in')),
                        ),
                      ),
                    ),
                    if (!_creating && !_adminMode)
                      Align(
                        alignment: Alignment.center,
                        child: TextButton(
                          onPressed: _busy ? null : _forgotPassword,
                          child: const Text('Forgot password?'),
                        ),
                      ),
                    TextButton(
                      onPressed: _busy || _adminMode
                          ? null
                          : () => setState(() => _creating = !_creating),
                      child: Text(
                        _creating
                            ? 'Already have an account? Sign in'
                            : 'New to ChargeSpot? Create an account',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _adminMode = !_adminMode;
                              _creating = false;
                            }),
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: Text(
                        _adminMode
                            ? 'Back to driver sign in'
                            : 'Administrator login',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const InfoCard(
                      child: Text(
                        'Your account and personal data are stored securely in your connected Supabase project. Never share your password.',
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
