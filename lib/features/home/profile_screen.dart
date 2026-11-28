// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/widgets/app_widgets.dart';
import '../authentication/auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.onManagerChanged});
  final ValueChanged<bool>? onManagerChanged;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? u;
  bool manager = false;
  @override
  void initState() {
    super.initState();
    AppRepository().user().then((v) {
      if (mounted) setState(() => u = v);
    });
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        InfoCard(
          child: ListTile(
            leading: const CircleAvatar(child: Text('AM')),
            title: Text(u?['name'] ?? 'Alex Morgan'),
            subtitle: Text(u?['email'] ?? 'alex.morgan@example.com'),
          ),
        ),
        const SizedBox(height: 15),
        InfoCard(
          child: SwitchListTile(
            title: const Text('Station Manager mode'),
            value: manager,
            onChanged: (v) {
              setState(() => manager = v);
              widget.onManagerChanged?.call(v);
            },
          ),
        ),
        const SizedBox(height: 15),
        const InfoCard(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.directions_car),
                title: Text('My vehicle'),
                subtitle: Text('Polestar 2 · 78 kWh'),
              ),
              ListTile(
                leading: Icon(Icons.help_outline),
                title: Text('Help & support'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: 'Sign out',
          icon: Icons.logout,
          onPressed: () async {
            await AppRepository().signOut();
            if (!c.mounted) return;
            Navigator.pushAndRemoveUntil(
              c,
              MaterialPageRoute(builder: (_) => const AuthScreen()),
              (_) => false,
            );
          },
        ),
      ],
    ),
  );
}
