import 'package:supabase_flutter/supabase_flutter.dart';

class AppRepository {
  SupabaseClient get _db => Supabase.instance.client;
  String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw AuthException('Please sign in again.');
    return id;
  }

  Future<Map<String, dynamic>?> user() async {
    final user = _db.auth.currentUser;
    if (user == null) return null;
    final profile = await _db
        .from('user_profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    return {
      'id': user.id,
      'name':
          profile?['full_name'] ??
          user.userMetadata?['full_name'] ??
          user.email?.split('@').first ??
          'Driver',
      'email': user.email ?? '',
      'role': user.appMetadata['role'] ?? 'driver',
      'is_blocked': profile?['is_blocked'] == true,
    };
  }

  Future<void> saveProfile(String name) async {
    await _db.from('user_profiles').upsert({
      'id': _uid,
      'full_name': name,
      'email': _db.auth.currentUser?.email,
    });
  }

  Future<void> signOut() => _db.auth.signOut();

  Future<List<Map<String, dynamic>>> sessions() async {
    final rows = await _db
        .from('charging_sessions')
        .select()
        .eq('user_id', _uid)
        .eq('is_deleted', false)
        .order('created_at', ascending: false);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> completedSessions() async {
    final rows = await _db
        .from('charging_sessions')
        .select()
        .eq('user_id', _uid)
        .eq('status', 'completed')
        .order('created_at', ascending: false);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> addSession(
    Map<String, dynamic> station, {
    DateTime? startTime,
    DateTime? endTime,
  }) async {
    await _db.from('charging_sessions').insert({
      'user_id': _uid,
      'station_id': station['id']?.toString(),
      'station_name': station['name']?.toString() ?? 'EV charging station',
      'station_address': station['address']?.toString() ?? '',
      'operator_name': station['operator']?.toString() ?? '',
      'latitude': station['latitude'],
      'longitude': station['longitude'],
      'status': 'planned',
      'start_time': startTime?.toIso8601String(),
      'end_time': endTime?.toIso8601String(),
    });
  }

  Future<void> updateSessionStatus(String id, String status) async {
    await _db.from('charging_sessions').update({
      'status': status,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id).eq('user_id', _uid);
  }

  Future<List<Map<String, dynamic>>> vehicles() async {
    final rows = await _db
        .from('vehicles')
        .select()
        .eq('user_id', _uid)
        .order('created_at');
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> addVehicle({
    required String make,
    required String model,
    String? year,
    String? plate,
    String? connectorType,
    double? batteryCapacityKwh,
  }) async {
    await _db.from('vehicles').insert({
      'user_id': _uid,
      'make': make,
      'model': model,
      'year': year,
      'plate': plate,
      'connector_type': connectorType,
      'battery_capacity_kwh': batteryCapacityKwh,
    });
  }

  Future<void> deleteVehicle(String id) async {
    await _db.from('vehicles').delete().eq('id', id).eq('user_id', _uid);
  }

  Future<int> deleteSessions(List<String> ids) async {
    if (ids.isEmpty) return 0;
    final archived = await _db
        .from('charging_sessions')
        .update({'is_deleted': true, 'updated_at': DateTime.now().toIso8601String()})
        .inFilter('id', ids)
        .eq('user_id', _uid)
        .eq('is_deleted', false)
        .select('id');
    return (archived as List).length;
  }

  Future<String> notificationPreference() async {
    final row = await _db
        .from('notification_preferences')
        .select('mode')
        .eq('user_id', _uid)
        .maybeSingle();
    return row?['mode']?.toString() ?? 'all_changes';
  }

  Future<void> setNotificationPreference(String mode) async {
    await _db.from('notification_preferences').upsert({
      'user_id': _uid,
      'mode': mode,
    });
  }

  Future<List<Map<String, dynamic>>> reports() async {
    final rows = await _db
        .from('station_reports')
        .select()
        .eq('user_id', _uid)
        .order('created_at', ascending: false);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> addReport(Map<String, dynamic> report) async {
    await _db.from('station_reports').insert({...report, 'user_id': _uid});
  }


  Future<List<Map<String, dynamic>>> adminDrivers() async {
    final rows = await _db.from('user_profiles')
        .select('id, full_name, email, is_blocked, created_at, role')
        .neq('role', 'administrator')
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> adminDriverDetails(String userId) async {
    final results = await Future.wait([
      _db.from('charging_sessions').select()
          .eq('user_id', userId).order('created_at', ascending: false),
      _db.from('vehicles').select()
          .eq('user_id', userId).order('created_at', ascending: false),
    ]);
    return {
      'sessions': (results[0] as List).map((e) => Map<String, dynamic>.from(e)).toList(),
      'vehicles': (results[1] as List).map((e) => Map<String, dynamic>.from(e)).toList(),
    };
  }

  Future<void> setDriverBlocked(String userId, bool blocked) async {
    await _db.rpc('admin_set_driver_blocked', params: {
      'target_user_id': userId,
      'blocked': blocked,
    });
  }

  Future<List<Map<String, dynamic>>> paymentMethods() async {
    final rows = await _db.from('payment_methods').select()
        .eq('user_id', _uid)
        .order('created_at', ascending: false);
    return rows.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> addPaymentMethod({
    required String brand,
    required String cardholderName,
    required String last4,
    required int month,
    required int year,
  }) async {
    await _db.from('payment_methods').insert({
      'user_id': _uid,
      'provider': 'manual',
      'provider_payment_method_id': 'manual-${DateTime.now().microsecondsSinceEpoch}',
      'brand': brand,
      'cardholder_name': cardholderName,
      'last4': last4,
      'exp_month': month,
      'exp_year': year,
      'is_default': true,
    });
  }

  Future<void> deletePaymentMethod(String id) async {
    await _db.from('payment_methods').delete().eq('id', id).eq('user_id', _uid);
  }

  Future<List<String>> favorites() async => <String>[];
  Future<bool> toggleFavorite(String stationId) async => true;
}
