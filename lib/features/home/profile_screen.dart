// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures, unnecessary_underscores
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/app_repository.dart';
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
  late Future<List<Map<String, dynamic>>> _vehicles;
  late Future<List<Map<String, dynamic>>> _sessions;
  late Future<String> _notifications;
  late Future<List<Map<String, dynamic>>> _paymentMethods;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _vehicles = AppRepository().vehicles();
    _sessions = AppRepository().sessions();
    _notifications = AppRepository().notificationPreference();
    _paymentMethods = Supabase.instance.client.from('payment_methods').select().order('created_at', ascending: false);
  }

  String get _initials => widget.userName
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .where((s) => s.isNotEmpty)
      .map((s) => s[0].toUpperCase())
      .join();

  Future<void> _addVehicle() async {
    final make = TextEditingController();
    final model = TextEditingController();
    final year = TextEditingController();
    final plate = TextEditingController();
    final connector = TextEditingController();
    final battery = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add vehicle'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: make,
                decoration: const InputDecoration(
                  labelText: 'Make (e.g. Tesla)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: model,
                decoration: const InputDecoration(
                  labelText: 'Model (e.g. Model 3)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: year,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Year (optional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: connector,
                decoration: const InputDecoration(
                  labelText: 'Connector type (e.g. CCS2, Type 2)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: battery,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Battery capacity (kWh)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: plate,
                decoration: const InputDecoration(
                  labelText: 'Plate (optional)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              make.text.trim().isNotEmpty && model.text.trim().isNotEmpty,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == true) {
      try {
        await AppRepository().addVehicle(
          make: make.text.trim(),
          model: model.text.trim(),
          year: year.text.trim().isEmpty ? null : year.text.trim(),
          plate: plate.text.trim().isEmpty ? null : plate.text.trim(),
          connectorType: connector.text.trim().isEmpty
              ? null
              : connector.text.trim(),
          batteryCapacityKwh: double.tryParse(battery.text.trim()),
        );
        if (mounted) setState(_reload);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Could not save vehicle: $e')));
        }
      }
    }

    make.dispose();
    model.dispose();
    year.dispose();
    plate.dispose();
    connector.dispose();
    battery.dispose();
  }

  void _showVehicleDetails(Map<String, dynamic> car) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        Widget detail(String label, String? value) => ListTile(
          dense: true,
          title: Text(
            label,
            style: const TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
          subtitle: Text(
            value == null || value.trim().isEmpty ? 'Not provided' : value,
            style: const TextStyle(
              color: AppTheme.navy,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${car['make']} ${car['model']}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy,
                  ),
                ),
                const SizedBox(height: 8),
                detail('Make', car['make']?.toString()),
                detail('Model', car['model']?.toString()),
                detail('Year', car['year']?.toString()),
                detail('Plate number', car['plate']?.toString()),
                detail('Connector type', car['connector_type']?.toString()),
                detail(
                  'Battery capacity',
                  car['battery_capacity_kwh'] == null
                      ? null
                      : '${car['battery_capacity_kwh']} kWh',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _deleteVehicle(car);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.danger,
                      side: const BorderSide(color: AppTheme.danger),
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete this vehicle'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteVehicle(Map<String, dynamic> car) async {
    final id = car['id']?.toString();
    if (id == null || id.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete vehicle?'),
        content: Text(
          'Delete ${car['make']} ${car['model']} from your vehicles? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await AppRepository().deleteVehicle(id);
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Vehicle deleted.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete vehicle: $error')),
      );
    }
  }

  Future<void> _addDemoPaymentMethod() async {
    final last4 = TextEditingController(text: '4242');
    final brand = TextEditingController(text: 'Visa');
    final month = TextEditingController(text: '12');
    final year = TextEditingController(text: '2028');
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add demo payment method'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: brand, decoration: const InputDecoration(labelText: 'Card brand')),
          TextField(controller: last4, keyboardType: TextInputType.number, maxLength: 4,
            decoration: const InputDecoration(labelText: 'Last 4 digits only')),
          Row(children: [
            Expanded(child: TextField(controller: month, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Expiry month'))),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: year, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Expiry year'))),
          ]),
          const SizedBox(height: 8),
          const Text('Demo only. Do not enter a real card number. Only the last four digits are stored.',
            style: TextStyle(fontSize: 12, color: AppTheme.muted)),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context,
            last4.text.trim().length == 4 && RegExp(r'^\d{4}
    final value = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Notification preferences'),
        children: [
          RadioListTile<String>(
            value: 'off',
            groupValue: current,
            title: const Text('Turn notifications off'),
            onChanged: (v) => Navigator.pop(context, v),
          ),
          RadioListTile<String>(
            value: 'session_end',
            groupValue: current,
            title: const Text('Notify me when a session ends'),
            onChanged: (v) => Navigator.pop(context, v),
          ),
          RadioListTile<String>(
            value: 'all_changes',
            groupValue: current,
            title: const Text('Notify me about all session changes'),
            onChanged: (v) => Navigator.pop(context, v),
          ),
        ],
      ),
    );

    if (value != null) {
      try {
        await AppRepository().setNotificationPreference(value);
        if (mounted) setState(_reload);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save preference: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), centerTitle: true),
      body: LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: CircleAvatar(
                        radius: 26,
                        backgroundColor: AppTheme.navy,
                        child: Text(
                          _initials.isEmpty ? 'CS' : _initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: Text(
                        widget.userName,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        widget.userEmail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _sessions,
                    builder: (context, sessionSnapshot) =>
                        FutureBuilder<List<Map<String, dynamic>>>(
                          future: _vehicles,
                          builder: (context, vehicleSnapshot) => Row(
                            children: [
                              Expanded(
                                child: _stat(
                                  'Total sessions',
                                  sessionSnapshot.data?.length.toString() ??
                                      '—',
                                  Icons.bolt,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _stat(
                                  'My vehicles',
                                  vehicleSnapshot.data?.length.toString() ??
                                      '—',
                                  Icons.directions_car,
                                ),
                              ),
                            ],
                          ),
                        ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'My vehicles',
                        style: TextStyle(
                          color: AppTheme.navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _addVehicle,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add vehicle'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 94,
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: _vehicles,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final items = snapshot.data ?? [];
                        if (items.isEmpty) {
                          return InfoCard(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.directions_car_outlined,
                                  color: AppTheme.muted,
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'No vehicles yet. Add your first car.',
                                    style: TextStyle(color: AppTheme.muted),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _addVehicle,
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          );
                        }
                        return ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final car = items[index];
                            return SizedBox(
                              width: 220,
                              child: Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(15),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(15),
                                  onTap: () => _showVehicleDetails(car),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(15),
                                      border: Border.all(
                                        color: AppTheme.border,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.electric_car,
                                          color: AppTheme.greenDark,
                                          size: 28,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${car['make']} ${car['model']}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.navy,
                                                ),
                                              ),
                                              Text(
                                                car['year']?.toString() ??
                                                    'Electric vehicle',
                                                style: const TextStyle(
                                                  color: AppTheme.muted,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right,
                                          color: AppTheme.muted,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('Payment methods', style: TextStyle(
                      color: AppTheme.navy, fontSize: 16, fontWeight: FontWeight.w800)),
                    TextButton.icon(onPressed: _addDemoPaymentMethod,
                      icon: const Icon(Icons.add, size: 18), label: const Text('Add demo card')),
                  ]),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _paymentMethods,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
                      final cards = snapshot.data ?? [];
                      if (cards.isEmpty) return const InfoCard(child: Text(
                        'No saved demo cards. Add a sample card to demonstrate payments.'));
                      return Column(children: cards.map((card) => Card(child: ListTile(
                        leading: const Icon(Icons.credit_card, color: AppTheme.greenDark),
                        title: Text('${card['brand'] ?? 'Card'} •••• ${card['last4'] ?? '0000'}'),
                        subtitle: Text('Expires ${card['exp_month'] ?? '--'}/${card['exp_year'] ?? '----'} · Demo only'),
                        trailing: IconButton(tooltip: 'Remove demo card',
                          icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
                          onPressed: () => _deleteDemoPaymentMethod(card['id'].toString())),
                      ))).toList());
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Preferences',
                    style: TextStyle(
                      color: AppTheme.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Card(
                    child: FutureBuilder<String>(
                      future: _notifications,
                      builder: (context, snapshot) {
                        final mode = snapshot.data ?? 'all_changes';
                        final label = mode == 'off'
                            ? 'Off'
                            : mode == 'session_end'
                            ? 'Session ends'
                            : 'All session changes';
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.notifications_outlined),
                          title: const Text('Notifications'),
                          subtitle: Text(label),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _chooseNotifications(mode),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: widget.onSignOut,
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.danger,
                        side: const BorderSide(color: AppTheme.danger),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ChargeSpot · Saudi Arabia',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppTheme.border),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.greenDark),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(fontSize: 10, color: AppTheme.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
).hasMatch(last4.text.trim()) &&
            (int.tryParse(month.text) ?? 0) >= 1 && (int.tryParse(month.text) ?? 13) <= 12 &&
            (int.tryParse(year.text) ?? 0) >= DateTime.now().year),
            child: const Text('Save demo card')),
        ],
      ),
    );
    if (result == true) {
      try {
        final db = Supabase.instance.client;
        await db.from('payment_methods').update({'is_default': false}).eq('is_default', true);
        await db.from('payment_methods').insert({
          'provider': 'demo',
          'provider_payment_method_id': 'demo-${DateTime.now().microsecondsSinceEpoch}',
          'brand': brand.text.trim().isEmpty ? 'Card' : brand.text.trim(),
          'last4': last4.text.trim(),
          'exp_month': int.parse(month.text.trim()),
          'exp_year': int.parse(year.text.trim()),
          'is_default': true,
        });
        if (mounted) setState(_reload);
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save demo card: $error')));
      }
    }
    last4.dispose(); brand.dispose(); month.dispose(); year.dispose();
  }

  Future<void> _deleteDemoPaymentMethod(String id) async {
    try {
      await Supabase.instance.client.from('payment_methods').delete().eq('id', id);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove demo card: $error')));
    }
  }

  Future<void> _chooseNotifications(String current) async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Notification preferences'),
        children: [
          RadioListTile<String>(
            value: 'off',
            groupValue: current,
            title: const Text('Turn notifications off'),
            onChanged: (v) => Navigator.pop(context, v),
          ),
          RadioListTile<String>(
            value: 'session_end',
            groupValue: current,
            title: const Text('Notify me when a session ends'),
            onChanged: (v) => Navigator.pop(context, v),
          ),
          RadioListTile<String>(
            value: 'all_changes',
            groupValue: current,
            title: const Text('Notify me about all session changes'),
            onChanged: (v) => Navigator.pop(context, v),
          ),
        ],
      ),
    );

    if (value != null) {
      try {
        await AppRepository().setNotificationPreference(value);
        if (mounted) setState(_reload);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save preference: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), centerTitle: true),
      body: LayoutBuilder(
        builder: (context, constraints) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: CircleAvatar(
                        radius: 26,
                        backgroundColor: AppTheme.navy,
                        child: Text(
                          _initials.isEmpty ? 'CS' : _initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: Text(
                        widget.userName,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        widget.userEmail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _sessions,
                    builder: (context, sessionSnapshot) =>
                        FutureBuilder<List<Map<String, dynamic>>>(
                          future: _vehicles,
                          builder: (context, vehicleSnapshot) => Row(
                            children: [
                              Expanded(
                                child: _stat(
                                  'Total sessions',
                                  sessionSnapshot.data?.length.toString() ??
                                      '—',
                                  Icons.bolt,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _stat(
                                  'My vehicles',
                                  vehicleSnapshot.data?.length.toString() ??
                                      '—',
                                  Icons.directions_car,
                                ),
                              ),
                            ],
                          ),
                        ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'My vehicles',
                        style: TextStyle(
                          color: AppTheme.navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _addVehicle,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add vehicle'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 94,
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: _vehicles,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final items = snapshot.data ?? [];
                        if (items.isEmpty) {
                          return InfoCard(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.directions_car_outlined,
                                  color: AppTheme.muted,
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'No vehicles yet. Add your first car.',
                                    style: TextStyle(color: AppTheme.muted),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _addVehicle,
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          );
                        }
                        return ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final car = items[index];
                            return SizedBox(
                              width: 220,
                              child: Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(15),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(15),
                                  onTap: () => _showVehicleDetails(car),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(15),
                                      border: Border.all(
                                        color: AppTheme.border,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.electric_car,
                                          color: AppTheme.greenDark,
                                          size: 28,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${car['make']} ${car['model']}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.navy,
                                                ),
                                              ),
                                              Text(
                                                car['year']?.toString() ??
                                                    'Electric vehicle',
                                                style: const TextStyle(
                                                  color: AppTheme.muted,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right,
                                          color: AppTheme.muted,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Preferences',
                    style: TextStyle(
                      color: AppTheme.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Card(
                    child: FutureBuilder<String>(
                      future: _notifications,
                      builder: (context, snapshot) {
                        final mode = snapshot.data ?? 'all_changes';
                        final label = mode == 'off'
                            ? 'Off'
                            : mode == 'session_end'
                            ? 'Session ends'
                            : 'All session changes';
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.notifications_outlined),
                          title: const Text('Notifications'),
                          subtitle: Text(label),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _chooseNotifications(mode),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: widget.onSignOut,
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.danger,
                        side: const BorderSide(color: AppTheme.danger),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'ChargeSpot · Saudi Arabia',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppTheme.border),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.greenDark),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navy,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(fontSize: 10, color: AppTheme.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
