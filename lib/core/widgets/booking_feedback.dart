// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_theme.dart';

String bookingErrorMessage(Object error) {
  if (error is PostgrestException) {
    final message = error.message;
    if (message.startsWith('You already have') ||
        message.startsWith('This charger') ||
        message.startsWith('This virtual charger') ||
        message.startsWith('This station') ||
        message.startsWith('Another driver') ||
        message.startsWith('Check-in') ||
        message.startsWith('Check in') ||
        message.startsWith('Choose a') ||
        message.startsWith('Only planned') ||
        message.startsWith('End the charging') ||
        message.startsWith('No unpaid') ||
        message.startsWith('Enter simulated') ||
        message.startsWith('Sign in') ||
        message.startsWith('Session not found')) {
      return message;
    }
  }
  return 'Unable to update your booking. Check your connection and try again.';
}

void showBookingFeedback(BuildContext context, String message, {bool error = true}) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Row(children: [
      Icon(error ? Icons.info_outline : Icons.check_circle_outline, color: Colors.white),
      const SizedBox(width: 10),
      Expanded(child: Text(message)),
    ]),
    behavior: SnackBarBehavior.floating,
    backgroundColor: error ? AppTheme.danger : AppTheme.greenDark,
    duration: Duration(seconds: error ? 6 : 3),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  ));
}
