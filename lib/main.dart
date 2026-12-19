// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/services/app_repository.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_widgets.dart';
import 'features/authentication/auth_screen.dart';
import 'features/home/home_screen.dart';
import 'features/admin/admin_dashboard_screen.dart';

const adminWeb = bool.fromEnvironment('ADMIN_WEB');

const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://bitgdkdmfkatwnjngrxf.supabase.co',
);
const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_Rz68Qfih01PC3Xfh_SVNDg_yDIlqVB3',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final configured =
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
  if (configured) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }
  runApp(ChargeSpotApp(configured: configured));
}

class ChargeSpotApp extends StatelessWidget {
  const ChargeSpotApp({super.key, required this.configured});
  final bool configured;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ChargeSpot',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: configured ? const AuthGate() : const BackendSetupScreen(),
  );
}

class BackendSetupScreen extends StatelessWidget {
  const BackendSetupScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.navy,
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandLogo(light: true),
              const SizedBox(height: 24),
              const Text(
                'Connect your Supabase project',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Add your Supabase project URL and publishable key using --dart-define. Then run supabase/schema.sql in your Supabase SQL Editor. No credentials are hard-coded in this app.',
                style: TextStyle(color: Color(0xFFAAB9C2), height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              const SelectableText(
                'flutter run --dart-define=SUPABASE_URL=YOUR_URL --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY',
                style: TextStyle(color: Colors.white, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    ),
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

  Future<void> _signedIn() async {
    final user = await AppRepository().user();
    if (mounted) setState(() => _user = user);
  }

  Future<void> _signedOut() async {
    await AppRepository().signOut();
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Scaffold(
        backgroundColor: AppTheme.navy,
        body: Center(child: BrandLogo(light: true)),
      );
    final user = _user;
    if (user == null) return AuthScreen(onAuthenticated: _signedIn, adminOnly: adminWeb);
    if (user['is_blocked'] == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await AppRepository().signOut();
        if (mounted) setState(() => _user = null);
      });
      return const Scaffold(
        body: Center(child: Text('This account has been blocked.')),
      );
    }
    if (user['role'] == 'admin')
      return AdminDashboardScreen(onSignOut: _signedOut);
    if (adminWeb) {
      return Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Administrator access required.'),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: _signedOut, child: const Text('Sign out')),
      ])));
    }
    return HomeScreen(
      userName: user['name']?.toString() ?? 'Driver',
      userEmail: user['email']?.toString() ?? '',
      onSignOut: _signedOut,
    );
  }
}
