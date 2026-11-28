// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

class AppTheme {
  static const navy = Color(0xFF142B3B),
      green = Color(0xFF21B573),
      greenDark = Color(0xFF16875A),
      bg = Color(0xFFF5F7F8),
      border = Color(0xFFE1E7EB),
      muted = Color(0xFF7B8994),
      danger = Color(0xFFDC4C4C);
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: bg,
    colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green),
    appBarTheme: const AppBarTheme(
      backgroundColor: bg,
      foregroundColor: navy,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: border),
      ),
    ),
  );
}
