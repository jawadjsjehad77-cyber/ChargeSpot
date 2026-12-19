// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import '../../core/services/app_repository.dart';
import '../../core/theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.userName, required this.userEmail, required this.onSignOut, required this.onNavigate, required this.onNameChanged});
  final String userName, userEmail;
  final Future<void> Function() onSignOut;
  final ValueChanged<int> onNavigate;
  final ValueChanged<String> onNameChanged;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<List<Map<String, dynamic>>> _vehicles;
  late Future<List<Map<String, dynamic>>> _sessions;
  late Future<String> _notifications;
  @override
  void initState() { super.initState(); _reload(); }
  void _reload() {
    _vehicles = AppRepository().vehicles();
    _sessions = AppRepository().sessions();
    _notifications = AppRepository().notificationPreference();
  }
  Future<void> _refresh() async {
    setState(_reload);
    await _vehicles;
    await _sessions;
    await _notifications;
  }
  String get _initials => widget.userName.trim().split(RegExp(r'\s+')).take(2).where((s) => s.isNotEmpty).map((s) => s[0].toUpperCase()).join();

  Future<void> _editProfile() async {
    final controller = TextEditingController(text: widget.userName);
    final key = GlobalKey<FormState>();
    final name = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Edit profile'),
      content: Form(key: key, child: TextFormField(
        controller: controller,
        textCapitalization: TextCapitalization.words,
        maxLength: 80,
        decoration: const InputDecoration(labelText: 'Full name'),
        validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your full name' : null,
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () {
          if (key.currentState?.validate() ?? false) Navigator.pop(ctx, controller.text.trim());
        }, child: const Text('Save changes')),
      ],
    ));
    controller.dispose();
    if (name == null || !mounted) return;
    try {
      await AppRepository().saveProfile(name);
      if (!mounted) return;
      widget.onNameChanged(name);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated'), behavior: SnackBarBehavior.floating));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to update your profile. Please try again.'), behavior: SnackBarBehavior.floating));
    }
  }

  Future<void> _chooseNotifications(String current) async {
    final value = await showDialog<String>(context: context, builder: (ctx) => SimpleDialog(
      title: const Text('Notification preferences'),
      children: [
        RadioListTile<String>(value: 'off', groupValue: current, title: const Text('Turn notifications off'), onChanged: (v) => Navigator.pop(ctx, v)),
        RadioListTile<String>(value: 'session_end', groupValue: current, title: const Text('When a session ends'), onChanged: (v) => Navigator.pop(ctx, v)),
        RadioListTile<String>(value: 'all_changes', groupValue: current, title: const Text('All session changes'), onChanged: (v) => Navigator.pop(ctx, v)),
      ],
    ));
    if (value != null) {
      await AppRepository().setNotificationPreference(value);
      if (mounted) setState(_reload);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile'), centerTitle: true),
    body: RefreshIndicator(onRefresh: _refresh, child: ListView(physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
      children: [
        Center(child: Column(children: [
          CircleAvatar(radius: 38, backgroundColor: AppTheme.navy, child: Text(_initials.isEmpty ? 'CS' : _initials, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800))),
          const SizedBox(height: 12),
          Text(widget.userName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppTheme.navy)),
          const SizedBox(height: 4),
          Text(widget.userEmail, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
          TextButton.icon(onPressed: _editProfile, icon: const Icon(Icons.edit_outlined, size: 17), label: const Text('Edit profile')),
        ])),
        const SizedBox(height: 28),
        FutureBuilder<List<Map<String, dynamic>>>(future: _sessions, builder: (context, s) =>
          FutureBuilder<List<Map<String, dynamic>>>(future: _vehicles, builder: (context, v) => Row(children: [
            Expanded(child: _stat('Total sessions', s.data?.length.toString() ?? '—', Icons.bolt, () => widget.onNavigate(1))),
            const SizedBox(width: 12),
            Expanded(child: _stat('My vehicles', v.data?.length.toString() ?? '—', Icons.directions_car, () => widget.onNavigate(2))),
          ]))),
        const SizedBox(height: 22),
        Card(child: FutureBuilder<String>(future: _notifications, builder: (context, s) {
          final mode = s.data ?? 'all_changes';
          final label = mode == 'off' ? 'Off' : mode == 'session_end' ? 'Session ends' : 'All session changes';
          return ListTile(leading: const Icon(Icons.notifications_outlined, color: AppTheme.greenDark), title: const Text('Notifications'), subtitle: Text(label), trailing: const Icon(Icons.chevron_right), onTap: () => _chooseNotifications(mode));
        })),
        const SizedBox(height: 18),
        OutlinedButton.icon(onPressed: widget.onSignOut, icon: const Icon(Icons.logout), label: const Text('Sign out'), style: OutlinedButton.styleFrom(foregroundColor: AppTheme.danger, side: const BorderSide(color: AppTheme.danger), minimumSize: const Size.fromHeight(50))),
        const SizedBox(height: 22),
        const Text('ChargeSpot · Saudi Arabia', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.muted, fontSize: 11)),
      ],
    )),
  );

  Widget _stat(String label, String value, IconData icon, VoidCallback onTap) => Card(
    child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10), child: Column(children: [
      Icon(icon, color: AppTheme.greenDark, size: 25),
      const SizedBox(height: 8),
      Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.navy)),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
      const SizedBox(height: 4),
      const Icon(Icons.arrow_forward, size: 14, color: AppTheme.muted),
    ]))),
  );
}
