// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.userName,
    required this.userEmail,
    required this.onSignOut,
  });

  final String userName;
  final String userEmail;
  final Future<void> Function() onSignOut;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _vehicle = 'Add your vehicle';

  @override
  void initState() {
    super.initState();
    _loadVehicle();
  }

  Future<void> _loadVehicle() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _vehicle = prefs.getString('cs_vehicle') ?? 'Add your vehicle');
    }
  }

  Future<void> _editVehicle() async {
    final controller = TextEditingController(
      text: _vehicle == 'Add your vehicle' ? '' : _vehicle,
    );
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('My vehicle'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Vehicle model',
            hintText: 'e.g. Tesla Model 3',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;

    final prefs = await SharedPreferences.getInstance();
    if (value.isEmpty) {
      await prefs.remove('cs_vehicle');
    } else {
      await prefs.setString('cs_vehicle', value);
    }
    if (mounted) {
      setState(() => _vehicle = value.isEmpty ? 'Add your vehicle' : value);
    }
  }

  void _showNotificationsInfo() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Charging notifications'),
        content: const Text(
          'Push alerts and live charger status require an integration with '
          'the charging network operator. They are not connected in this '
          'version, so check the operator app for live updates.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Help & support'),
        content: const Text(
          'Search by station name, city, or operator. Open a station to view '
          'its listed connector and power, then use Get directions to open '
          'Google Maps. Confirm availability and pricing with the operator '
          'before travelling.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  String get _initials {
    final parts = widget.userName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'CS';
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: CircleAvatar(
                radius: 27,
                backgroundColor: AppTheme.navy,
                child: Text(
                  _initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              title: Text(
                widget.userName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(widget.userEmail),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Account',
            style: TextStyle(
              color: AppTheme.navy,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.directions_car_outlined),
                  title: const Text('My vehicle'),
                  subtitle: Text(_vehicle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _editVehicle,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Notifications'),
                  subtitle: const Text('Operator alerts are not connected'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _showNotificationsInfo,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.help_outline),
                  title: const Text('Help & support'),
                  subtitle: const Text('How to find and navigate to chargers'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _showHelp,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () async => widget.onSignOut(),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.danger,
                side: const BorderSide(color: AppTheme.danger),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'ChargeSpot · Saudi Arabia',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}