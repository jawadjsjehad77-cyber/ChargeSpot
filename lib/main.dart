// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/splash/splash_screen.dart';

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
    home: const SplashScreen(),
  );
}
