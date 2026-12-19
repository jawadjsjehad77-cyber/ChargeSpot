// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/app_repository.dart';
import '../../core/services/charging_station_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import 'station_usage_report_screen.dart';
import 'station_editor_screen.dart';
import '../../core/services/virtual_station_directory.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.onSignOut});
  final Future<void> Function() onSignOut;
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}
class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _db = Supabase.instance.client;
  late Future<Map<String, int>> _stats;
  late Future<double> _revenue;
  late Future<List<Map<String, dynamic>>> _chargers;
  late Future<List<Map<String, dynamic>>> _users;
  @override
  void initState() { super.initState(); _reload(); }
  void _reload() {
    _stats = _loadStats();
    _revenue = _loadRevenue();
    _chargers = _loadAllStations();
    _users = AppRepository().adminDrivers();
  }
  Future<List<Map<String, dynamic>>> _loadAllStations() async {
    // Match the nearby-station directory used by the driver's Search screen.
    final nearby = kIsWeb
        ? (await AppRepository().catalog()).where((station) => station['archived'] != true).map(catalogStation).toList()
        : await ChargingStationService().nearbyStations();
    return nearby.map((item) => <String, dynamic>{
      ...item,
      'id': item['id'],
      'station_name': item['name'],
      'station_address': item['address'],
      'operator_name': item['operator'],
      'connector_type': item['connector'],
      'power_kw': null,
      'status': item['managed'] == true ? 'active' : 'directory_listing',
      'isDirectoryOnly': true,
      'latitude': item['latitude'],
      'longitude': item['longitude'],
      'distanceMeters': item['distanceMeters'],
    }).toList();
  }

  Future<Map<String, int>> _loadStats() async {
    final today = DateTime.now();
    final midnight = DateTime(today.year, today.month, today.day).toIso8601String();
    final active = await _virtualChargers();
    final sessions = await _db.from('charging_sessions').select('id')
        .gte('created_at', midnight).eq('is_demo', false);
    final reservations = await _db.from('reservations').select('id')
        .eq('status', 'reserved').eq('is_demo', false);
    final blocked = await _db.from('user_profiles').select('id').eq('is_blocked', true);
    return {
      'Active stations': active.map((port) => port['station_id']).toSet().length,
      'Active chargers': active.length,
      'Sessions today': sessions.length,
      'Reservations': reservations.length,
      'Blocked drivers': blocked.length,
    };
  }

  Future<double> _loadRevenue() async {
    final now = DateTime.now();
    final rows = await _db.from('payment_transactions').select('amount')
        .eq('is_simulated', true).eq('status','succeeded')
        .gte('created_at',DateTime(now.year,now.month,now.day).toUtc().toIso8601String());
    return rows.fold<double>(0,(sum,row)=>sum+((row['amount'] as num?)?.toDouble()??0));
  }

  Future<List<Map<String, dynamic>>> _virtualChargers() async {
    final stations = await AppRepository().catalog();
    return [
      for (final row in stations.where((s) => s['archived'] != true))
        for (final port in virtualPorts(catalogStation(row)))
          if (port['availability'] != 'out_of_service')
            {...port, 'station_name': row['name'], 'station_id': row['id'], 'status': port['availability']},
    ];
  }

  Future<void> _manageStation([Map<String, dynamic>? station]) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => StationEditorScreen(station: station)));
    if (mounted) setState(_reload);
  }

  Future<void> _openOverviewDetail(String title) async {
    final dynamic rows;
    if (title == 'Active stations') {
      rows = (await AppRepository().catalog()).where((row) => row['archived'] != true && virtualPorts(catalogStation(row)).any((port) => port['availability'] != 'out_of_service')).toList();
    } else if (title == 'Active chargers') {
      rows = await _virtualChargers();
    } else if (title == 'Sessions today') {
      final now = DateTime.now();
      rows = await _db.from('charging_sessions').select()
          .gte('created_at', DateTime(now.year, now.month, now.day).toIso8601String())
          .eq('is_demo', false).order('created_at', ascending: false);
    } else if (title == 'Reservations') {
      rows = await _db.from('reservations').select().eq('status', 'reserved')
          .eq('is_demo', false).order('start_at');
    } else {
      rows = await _db.from('user_profiles').select()
          .eq('is_blocked', true).order('created_at', ascending: false);
    }
    if (!mounted) return;
    final records = (rows as List).map((e) => Map<String, dynamic>.from(e)).toList();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 440,
          child: records.isEmpty
              ? const Text('No matching live records are currently available.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: records.length,
                  itemBuilder: (_, index) {
                    final row = records[index];
                    final name = row['station_name'] ?? row['name'] ?? row['full_name'] ?? 'Record';
                    final detail = row['status'] ?? row['email'] ?? row['station_address'] ?? '';
                    final isBlockedDriver = title == 'Blocked drivers';
                    final stationName = (row['station_name'] ?? row['name'] ?? '').toString().trim();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(name.toString(), style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.navy)),
                      subtitle: Text(detail.toString()),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: isBlockedDriver
                          ? () {
                              Navigator.pop(ctx);
                              _openDriver(row);
                            }
                          : stationName.isNotEmpty
                              ? () {
                                  Navigator.pop(ctx);
                                  _openStationByName(stationName);
                                }
                              : null,
                    );
                  },
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }
  Future<void> _setStatus(Map<String, dynamic> charger, String status) async {
    await _db.from('chargers').update({'status': status, 'updated_at': DateTime.now().toIso8601String()}).eq('id', charger['id']);
    if (mounted) setState(_reload);
  }
  Future<void> _openDriver(Map<String, dynamic> driver) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => AdminDriverDetailsScreen(driver: driver)));
    if (mounted) setState(_reload);
  }
  Future<void> _openStationReport(Map<String, dynamic> charger) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => StationUsageReportScreen(charger: charger, onFlag: (status) => _setStatus(charger, status))));
    if (mounted) setState(_reload);
  }

  Future<void> _openStationByName(String stationName) async {
    final stations = await _chargers;
    final normalized = stationName.trim().toLowerCase();
    Map<String, dynamic>? station;
    for (final candidate in stations) {
      final name = (candidate['station_name'] ?? candidate['name'] ?? '').toString().trim().toLowerCase();
      if (name == normalized) {
        station = candidate;
        break;
      }
    }
    station ??= {
      'station_name': stationName,
      'station_address': '',
      'status': 'directory_listing',
      'isDirectoryOnly': true,
    };
    if (!mounted) return;
    await _openStationReport(station);
  }
  Widget _stationCard(Map<String, dynamic> charger) {
    final name = (charger['station_name'] ?? charger['name'] ?? 'Charging station').toString();
    final address = (charger['station_address'] ?? charger['address'] ?? '').toString().trim();
    final rawStatus = (charger['status'] ?? 'unknown').toString();
    final status = charger['isDirectoryOnly'] == true
        ? 'MAPPED'
        : rawStatus.replaceAll('_', ' ').toUpperCase();
    final active = rawStatus.toLowerCase() == 'active';
    final statusColor = active ? AppTheme.greenDark : AppTheme.muted;
    final operatorName = (charger['operator_name'] ?? charger['operator'] ?? '').toString().trim();
    final connector = (charger['connector_type'] ?? charger['connector'] ?? '').toString().trim();
    final hasPower = charger['power_kw'] != null || charger['power'] != null;
    final power = charger['power_kw'] ?? charger['power'];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openStationReport(charger),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 46, height: 46,
                decoration: BoxDecoration(color: AppTheme.lightGreen, borderRadius: BorderRadius.circular(13)),
                child: const Icon(Icons.ev_station, color: AppTheme.greenDark, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.navy)),
                if (operatorName.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(operatorName, style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
                ],
              ])),
              IconButton(onPressed: () => _manageStation(charger), icon: const Icon(Icons.edit_outlined, color: AppTheme.greenDark), tooltip: 'Manage station and chargers'),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: statusColor.withOpacity(.10), borderRadius: BorderRadius.circular(20)),
                child: Text(charger['managed'] == true ? 'VIRTUAL' : status, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: statusColor)),
              ),
            ]),
            if (address.isNotEmpty) ...[
              const SizedBox(height: 13),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.location_on_outlined, size: 16, color: AppTheme.muted),
                const SizedBox(width: 6),
                Expanded(child: Text(address, style: const TextStyle(fontSize: 12, color: AppTheme.muted))),
              ]),
            ],
            if (connector.isNotEmpty || hasPower) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (connector.isNotEmpty) _stationInfoTag(Icons.electrical_services, connector),
                if (hasPower) _stationInfoTag(Icons.bolt, '$power kW'),
              ]),
            ],
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.analytics_outlined, size: 17, color: AppTheme.greenDark),
              const SizedBox(width: 7),
              const Expanded(child: Text('Usage & Revenue report', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.greenDark))),
              const Text('View report', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.navy)),
              const SizedBox(width: 4),
              const Icon(Icons.arrow_forward_ios, size: 11, color: AppTheme.navy),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _stationInfoTag(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(color: AppTheme.lightGreen.withOpacity(.55), borderRadius: BorderRadius.circular(8)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 13, color: AppTheme.greenDark),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.navy)),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Administrator dashboard'), actions: [IconButton(onPressed: widget.onSignOut, icon: const Icon(Icons.logout), tooltip: 'Sign out')]),
    body: RefreshIndicator(onRefresh: () async { setState(_reload); await Future.wait([_stats, _users]); }, child: ListView(padding: const EdgeInsets.all(18), children: [
      const Center(child: BrandLogo()), const SizedBox(height: 20),
      const Text('Overview', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppTheme.navy)),
      const SizedBox(height: 10),
      FutureBuilder<Map<String, int>>(future: _stats, builder: (context, s) {
        if (s.hasError) return InfoCard(child: Text('Unable to load statistics: ${s.error}'));
        if (!s.hasData) return const LinearProgressIndicator();
        return GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, childAspectRatio: 1.8, children: s.data!.entries.map((e) => Card(clipBehavior: Clip.antiAlias, child: InkWell(onTap: () => _openOverviewDetail(e.key), child: Padding(padding: const EdgeInsets.all(12), child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${e.value}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.greenDark)), Row(children: [Expanded(child: Text(e.key, style: const TextStyle(color: AppTheme.muted, fontSize: 12))), const Icon(Icons.arrow_forward_ios, size: 11, color: AppTheme.greenDark)])]))))).toList());
      }),
      const SizedBox(height: 10),
      FutureBuilder<double>(future: _revenue, builder: (context,s) => InfoCard(child: Row(children: [
        const Icon(Icons.payments_outlined,color:AppTheme.greenDark), const SizedBox(width:10),
        const Expanded(child: Text('Simulated revenue today',style:TextStyle(fontWeight:FontWeight.w700,color:AppTheme.navy))),
        Text(s.hasError ? 'Unavailable' : s.hasData ? 'SAR ${s.data!.toStringAsFixed(2)}' : '…', style:const TextStyle(fontWeight:FontWeight.w800,color:AppTheme.greenDark)),
      ]))),
      const SizedBox(height: 22),
      Row(children: [const Expanded(child: Text('Station management', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppTheme.navy))), TextButton.icon(onPressed: () => _manageStation(), icon: const Icon(Icons.add), label: const Text('Add station'))]),
      const SizedBox(height: 4),
      Text(kIsWeb ? 'Manage all registered virtual stations and chargers.' : 'Stations shown here match the nearby stations available in the Search screen.', style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, dynamic>>>(future: _chargers, builder: (context, s) {
        if (s.hasError) return InfoCard(child: Text('Unable to load chargers: ${s.error}'));
        if (!s.hasData) return const LinearProgressIndicator();
        if (s.data!.isEmpty) return const InfoCard(child: Text('No stations are available in the directory right now.'));
        return Column(children: s.data!.map((c) => _stationCard(c)).toList());
      }),
      const SizedBox(height: 22),
      const Text('Driver accounts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.navy)),
      const SizedBox(height: 6),
      const Text('Select a driver to inspect their sessions and registered vehicles, or block their account.', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
      const SizedBox(height: 8),
      FutureBuilder<List<Map<String, dynamic>>>(future: _users, builder: (context, s) {
        if (s.hasError) return InfoCard(child: Text('Unable to load drivers: ${s.error}'));
        if (!s.hasData) return const LinearProgressIndicator();
        if (s.data!.isEmpty) return const InfoCard(child: Text('No driver accounts found.'));
        return Column(children: s.data!.map((u) => Card(child: ListTile(onTap: () => _openDriver(u), leading: const CircleAvatar(child: Icon(Icons.person)), title: Text(u['full_name'] ?? 'Driver'), subtitle: Text('${u['email'] ?? ''}\n${u['is_blocked'] == true ? 'Blocked' : 'Active'}'), isThreeLine: true, trailing: const Icon(Icons.chevron_right)))).toList());
      }),
      const SizedBox(height: 18),
      const InfoCard(child: Text('Charger occupancy, tariff and payments refer to the virtual ChargeSpot network. Real hardware and payment providers are not connected.', style: TextStyle(color: AppTheme.muted, fontSize: 12))),
    ])),
  );
}

class AdminDriverDetailsScreen extends StatefulWidget {
  const AdminDriverDetailsScreen({super.key, required this.driver});
  final Map<String, dynamic> driver;
  @override
  State<AdminDriverDetailsScreen> createState() => _AdminDriverDetailsScreenState();
}
class _AdminDriverDetailsScreenState extends State<AdminDriverDetailsScreen> {
  late Future<Map<String, dynamic>> _details;
  bool _busy = false;
  @override
  void initState() { super.initState(); _reload(); }
  void _reload() => _details = AppRepository().adminDriverDetails(widget.driver['id'].toString());
  Future<void> _toggleBlocked() async {
    final current = widget.driver['is_blocked'] == true;
    final next = !current;
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: Text(next ? 'Block this driver?' : 'Unblock this driver?'), content: Text(next ? 'This driver will be denied access to ChargeSpot when they sign in.' : 'This driver will be allowed to sign in again.'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(next ? 'Block account' : 'Unblock account'))]));
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      await AppRepository().setDriverBlocked(widget.driver['id'].toString(), next);
      if (!mounted) return;
      setState(() { widget.driver['is_blocked'] = next; _reload(); });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(next ? 'Driver account blocked.' : 'Driver account unblocked.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update account: $e')));
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Driver details'), centerTitle: true),
    body: FutureBuilder<Map<String, dynamic>>(future: _details, builder: (context, s) {
      if (s.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      if (s.hasError) return Center(child: Text('Unable to load driver details: ${s.error}'));
      final data = s.data!;
      final sessions = data['sessions'] as List<Map<String, dynamic>>;
      final vehicles = data['vehicles'] as List<Map<String, dynamic>>;
      final blocked = widget.driver['is_blocked'] == true;
      return ListView(padding: const EdgeInsets.all(18), children: [
        Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.person)), title: Text(widget.driver['full_name'] ?? 'Driver', style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(widget.driver['email'] ?? ''))),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: _count('Sessions', sessions.length)), const SizedBox(width: 10), Expanded(child: _count('Vehicles', vehicles.length))]),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _busy ? null : _toggleBlocked, style: FilledButton.styleFrom(backgroundColor: blocked ? AppTheme.greenDark : AppTheme.danger), icon: Icon(blocked ? Icons.lock_open : Icons.block), label: Text(_busy ? 'Please wait…' : (blocked ? 'Unblock driver' : 'Block driver'))),
        const SizedBox(height: 22),
        const Text('Charging sessions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.navy)),
        if (sessions.isEmpty) const InfoCard(child: Text('This driver has no saved sessions.')),
        ...sessions.map((s) => Card(child: ListTile(leading: const Icon(Icons.bolt, color: AppTheme.greenDark), title: Text(s['station_name'] ?? 'Charging station'), subtitle: Text('${s['station_address'] ?? ''}\nStatus: ${s['status'] ?? 'Unknown'}'), isThreeLine: true))),
        const SizedBox(height: 18),
        const Text('Registered vehicles', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.navy)),
        if (vehicles.isEmpty) const InfoCard(child: Text('This driver has no registered vehicles.')),
        ...vehicles.map((v) => Card(child: ListTile(leading: const Icon(Icons.electric_car, color: AppTheme.greenDark), title: Text('${v['make']} ${v['model']}'), subtitle: Text([v['year'], v['plate'], v['connector_type']].where((x) => x != null && x.toString().isNotEmpty).join(' · '))))),
      ]);
    }),
  );
  Widget _count(String label, int count) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [Text('$count', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: AppTheme.greenDark)), Text(label, style: const TextStyle(color: AppTheme.muted))])));
}
