// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/widgets/app_widgets.dart';
import '../authentication/auth_screen.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 28),
            const BrandLogo(),
            const Spacer(),
            const Center(
              child: Icon(
                Icons.ev_station,
                size: 150,
                color: Color(0xFF21B573),
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              'Charge smarter.\\nDrive farther.',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            const Text(
              'Find nearby charging stations, track sessions, and stay powered wherever you go.',
            ),
            const Spacer(),
            PrimaryButton(
              label: 'Get started',
              onPressed: () => Navigator.pushReplacement(
                c,
                MaterialPageRoute(builder: (_) => const AuthScreen()),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
