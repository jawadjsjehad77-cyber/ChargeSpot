// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/services/app_repository.dart';
import '../../core/widgets/app_widgets.dart';
import '../home/home_screen.dart';
import '../onboarding/onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _openNextScreen();
  }

  Future<void> _openNextScreen() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final user = await AppRepository().user();

    if (!mounted) return;
    final nextScreen = user == null
        ? const OnboardingScreen()
        : const HomeScreen();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: BrandLogo()));
  }
}
