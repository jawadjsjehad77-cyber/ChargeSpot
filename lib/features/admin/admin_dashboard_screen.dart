// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.onSignOut});
  final Future<void> Function() onSignOut;
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _db = Supabase.instance.client;
  late Future<Map<String, int>> _stats;
  late Future<List<Map<String, dynamic>>> _chargers;
  late Future<List<Map<String, dynamic>>> _users;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _stats = _loadStats();
    _chargers = _db
        .from('chargers')
        .select()
        .order('created_at', ascending: false);
    _users = _db
        .from('user_profiles')
        .select()
        .order('created_at', ascending: false);
  }

  Future<Map<String, int>> _loadStats() async {
    final active = await _db
        .from('chargers')
        .select('id')
        .eq('status', 'active');
    final sessions = await _db
        .from('charging_sessions')
        .select('id')
        .gte('created_at', DateTime.now().toIso8601String().substring(0, 10));
    final reservations = await _db
        .from('reservations')
        .select('id')
        .eq('status', 'reserved');
    final flagged = await _db
        .from('chargers')
        .select('id')
        .neq('status', 'active');
    return {
      'Active chargers': active.length,
      'Sessions today': sessions.length,
      'Reservations': reservations.length,
      'Flagged / unavailable': flagged.length,
    };
  }

  Future<void> _setStatus(Map<String, dynamic> charger, String status) async {
    await _db
        .from('chargers')
        .update({
          'status': status,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', charger['id']);
    if (mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Administrator dashboard'),
      actions: [
        IconButton(
          onPressed: widget.onSignOut,
          icon: const Icon(Icons.logout),
          tooltip: 'Sign out',
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: () async {
        setState(_reload);
        await _stats;
      },
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const BrandLogo(),
          const SizedBox(height: 18),
          const Text(
            'Overview',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppTheme.navy,
            ),
          ),
          const SizedBox(height: 10),
          FutureBuilder<Map<String, int>>(
            future: _stats,
            builder: (context, s) {
              if (s.hasError)
                return InfoCard(
                  child: Text('Unable to load statistics: ${s.error}'),
                );
              if (!s.hasData)
                return const InfoCard(
                  child: Center(child: CircularProgressIndicator()),
                );
              final entries = s.data!.entries.toList();
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                childAspectRatio: 1.8,
                children: entries
                    .map(
                      (e) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${e.value}',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.greenDark,
                                ),
                              ),
                              Text(
                                e.key,
                                style: const TextStyle(
                                  color: AppTheme.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text(
            'Charger management',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.navy,
            ),
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _chargers,
            builder: (context, s) {
              if (s.hasError)
                return InfoCard(
                  child: Text('Unable to load chargers: ${s.error}'),
                );
              if (!s.hasData) return const LinearProgressIndicator();
              if (s.data!.isEmpty)
                return const InfoCard(
                  child: Text(
                    'No charger records yet. Add charger records through the secured Supabase admin console.',
                  ),
                );
              return Column(
                children: s.data!
                    .map(
                      (c) => Card(
                        child: ListTile(
                          title: Text(c['station_name'] ?? 'Charger'),
                          subtitle: Text(
                            '${c['station_address'] ?? ''} • ${c['status']}',
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) => _setStatus(c, v),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'active',
                                child: Text('Active'),
                              ),
                              PopupMenuItem(
                                value: 'flagged',
                                child: Text('Flagged'),
                              ),
                              PopupMenuItem(
                                value: 'out_of_service',
                                child: Text('Out of service'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text(
            'Driver accounts',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.navy,
            ),
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _users,
            builder: (context, s) {
              if (s.hasError)
                return InfoCard(
                  child: Text('Unable to load drivers: ${s.error}'),
                );
              if (!s.hasData) return const LinearProgressIndicator();
              return Column(
                children: s.data!
                    .map(
                      (u) => ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.person)),
                        title: Text(u['full_name'] ?? 'Driver'),
                        subtitle: Text(u['email'] ?? ''),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const InfoCard(
            child: Text(
              'Reports, revenue totals, charger occupancy and payment summaries require complete operator and payment-provider data. No estimated revenue is displayed as real revenue.',
              style: TextStyle(color: AppTheme.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}
