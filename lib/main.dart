import 'package:flutter/material.dart';

import 'core/services/app_repository.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_widgets.dart';
import 'features/authentication/auth_screen.dart';
import 'features/home/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChargeSpotApp());
}

class ChargeSpotApp extends StatelessWidget {
  const ChargeSpotApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ChargeSpot',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const AuthGate(),
      );
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Map<String, dynamic>? _user;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restoreUser();
  }

  Future<void> _restoreUser() async {
    try {
      final user = await AppRepository().user();
      if (!mounted) return;
      setState(() {
        _user = user;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _signedIn(String name, String email) {
    setState(() => _user = {'name': name, 'email': email});
  }

  Future<void> _signedOut() async {
    await AppRepository().signOut();
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppTheme.navy,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(size: 64),
              SizedBox(height: 14),
              Logo(light: true, large: true),
            ],
          ),
        ),
      );
    }

    final user = _user;
    if (user == null) {
      return AuthScreen(onAuthenticated: _signedIn);
    }

    return HomeScreen(
      userName: user['name']?.toString() ?? 'Driver',
      userEmail: user['email']?.toString() ?? '',
      onSignOut: _signedOut,
    );
  }
}