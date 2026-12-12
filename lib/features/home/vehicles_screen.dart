// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/services/app_repository.dart';
import '../../core/theme/app_theme.dart';

class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});
  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  late Future<List<Map<String, dynamic>>> _vehicles;
  @override
  void initState() { super.initState(); _reload(); }
  void _reload() => _vehicles = AppRepository().vehicles();

  Future<void> _assignVehicle() async {
    final make = TextEditingController();
    final model = TextEditingController();
    final year = TextEditingController();
    final plate = TextEditingController();
    final connector = TextEditingController();
    final battery = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign your car'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: make,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Make'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Vehicle make is required'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: model,
                  decoration: const InputDecoration(labelText: 'Model'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter your vehicle model'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: year,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                  decoration: const InputDecoration(labelText: 'Year'),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Year is required';
                    final value = int.tryParse(v);
                    return value == null || value < 1990 || value > DateTime.now().year + 1
                        ? 'Enter a valid model year'
                        : null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: plate,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                  decoration: const InputDecoration(labelText: 'Plate number', counterText: ''),
                  validator: (v) => RegExp(r'^\d{4}$').hasMatch(v ?? '')
                      ? null
                      : 'Enter exactly 4 digits',
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: connector,
                  decoration: const InputDecoration(labelText: 'Connector type'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Connector type is required'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: battery,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d?)?$'))],
                  decoration: const InputDecoration(
                    labelText: 'Battery capacity (kWh)',
                    hintText: 'Must be greater than 0',
                  ),
                  validator: (v) {
                    final value = double.tryParse(v?.trim() ?? '');
                    return value == null || !value.isFinite || value <= 0 || value > 250
                        ? 'Enter a battery capacity greater than 0 (up to 250 kWh)'
                        : null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Save car'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await AppRepository().addVehicle(
          make: make.text.trim(),
          model: model.text.trim(),
          year: year.text.trim().isEmpty ? null : year.text.trim(),
          plate: plate.text.trim(),
          connectorType: connector.text.trim().isEmpty ? null : connector.text.trim(),
          batteryCapacityKwh: double.tryParse(battery.text.trim()),
        );
        if (mounted) setState(_reload);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save vehicle: $e')),
          );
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

  Future<void> _delete(Map<String, dynamic> car) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Remove vehicle?'),
      content: Text('Remove ${car['make']} ${car['model']} from your account?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
      ],
    ));
    if (yes == true) {
      await AppRepository().deleteVehicle(car['id'].toString());
      if (mounted) setState(_reload);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My vehicles'), centerTitle: true),
    body: RefreshIndicator(
      onRefresh: () async { setState(_reload); await _vehicles; },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _vehicles,
        builder: (context, s) {
          if (s.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Center(child: Text('Unable to load vehicles: ${s.error}'));
          final cars = s.data ?? [];
          if (cars.isEmpty) return ListView(children: [
            const SizedBox(height: 150),
            Icon(Icons.directions_car_outlined, size: 64, color: AppTheme.green),
            const SizedBox(height: 18),
            Center(child: InkWell(onTap: _assignVehicle, child: const Padding(padding: EdgeInsets.all(8), child: Text('Want to assign your car?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.navy))))),
            const SizedBox(height: 14),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 36), child: FilledButton(onPressed: _assignVehicle, child: const Text('Assign car'))),
          ]);
          return ListView(padding: const EdgeInsets.all(18), children: [
            FilledButton.icon(onPressed: _assignVehicle, icon: const Icon(Icons.add), label: const Text('Assign another car')),
            const SizedBox(height: 14),
            ...cars.map((car) => Card(child: ListTile(
              leading: const Icon(Icons.electric_car, color: AppTheme.greenDark, size: 30),
              title: Text('${car['make']} ${car['model']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([car['year'], car['plate'], car['connector_type']].where((v) => v != null && v.toString().isNotEmpty).join(' · ')),
              trailing: IconButton(icon: const Icon(Icons.delete_outline, color: AppTheme.danger), onPressed: () => _delete(car)),
            ))),
          ]);
        },
      ),
    ),
  );
}
