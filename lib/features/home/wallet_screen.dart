// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Wallet')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          height: 175,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.navy,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ChargeSpot',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              Spacer(),
              Text('DEFAULT PAYMENT', style: TextStyle(color: Colors.white70)),
              Text(
                '•••• 4242',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'ALEX MORGAN                         VISA',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const InfoCard(
          child: ListTile(
            leading: Icon(Icons.credit_card),
            title: Text('Visa ending in 4242'),
            subtitle: Text('Expires 08/28'),
            trailing: Text('Default'),
          ),
        ),
        const SizedBox(height: 12),
        InfoCard(
          child: ListTile(
            leading: const Icon(Icons.add),
            title: const Text('Add payment method'),
            onTap: () => ScaffoldMessenger.of(c).showSnackBar(
              const SnackBar(
                content: Text('Payment provider integration required.'),
              ),
            ),
          ),
        ),
        const Text('Demo payments are simulated; no real card is charged.'),
      ],
    ),
  );
}
