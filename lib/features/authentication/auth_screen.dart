// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/services/app_repository.dart';
import '../../core/validators/input_validators.dart';
import '../../core/widgets/app_widgets.dart';
import '../home/home_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hidePassword = true;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _continueInDemo() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await AppRepository().saveUser(
        _nameController.text.trim(),
        _emailController.text.trim(),
      );

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save your demo profile. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(23),
          children: [
            const SizedBox(height: 20),
            const Center(child: BrandLogo()),
            const SizedBox(height: 45),
            const Icon(Icons.bolt, size: 75, color: Color(0xFF21B573)),
            const Text(
              'Welcome to ChargeSpot',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            ),
            const Text(
              'Create a local demo profile to explore the application.',
            ),
            const SizedBox(height: 22),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: InputValidators.name,
                  ),
                  const SizedBox(height: 13),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                    ),
                    validator: InputValidators.email,
                  ),
                  const SizedBox(height: 13),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _hidePassword,
                    validator: InputValidators.password,
                    decoration: InputDecoration(
                      labelText: 'Demo password',
                      suffixIcon: IconButton(
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility
                              : Icons.visibility_off,
                        ),
                        onPressed: () {
                          setState(() => _hidePassword = !_hidePassword);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: _isSubmitting
                        ? 'Please wait...'
                        : 'Continue in demo',
                    onPressed: _isSubmitting ? null : _continueInDemo,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            const Text(
              'Demo mode only: these details are validated and stored locally. '
              'No server authentication or real account is created.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
