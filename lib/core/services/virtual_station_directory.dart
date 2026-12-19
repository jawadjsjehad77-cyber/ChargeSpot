import 'station_connectors.dart';

/// All prices and statuses below describe the virtual charging network, not OSM's
/// physical chargers. An unmapped station gets one default virtual port on booking.
List<Map<String, dynamic>> virtualPorts(Map<String, dynamic> station) {
  final raw = station['virtualPorts'];
  if (raw is List) {
    return raw.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }
  if (station['catalogUnavailable'] == true) return [];
  return [
    {
      'id': null,
      'label': 'Port 1',
      'connector': StationConnectors.label(station),
      'power_kw': 50,
      'price_per_kwh': 1.0,
      'availability': 'available',
      'sensor_status': 'available',
    },
  ];
}

String virtualPriceLabel(Map<String, dynamic> station) {
  final ports = virtualPorts(station);
  if (ports.isEmpty) return 'Rate unavailable';
  final prices = ports.map((p) => (p['price_per_kwh'] as num).toDouble()).toList()..sort();
  return 'From SAR ${prices.first.toStringAsFixed(2)}/kWh (simulated)';
}

String virtualAvailabilityLabel(Map<String, dynamic> station) {
  final ports = virtualPorts(station);
  if (ports.isEmpty) return 'No virtual ports';
  final available = ports.where((p) => p['availability'] == 'available').length;
  return '$available/${ports.length} virtual ports available';
}

Map<String, dynamic> catalogStation(Map<String, dynamic> row) {
  final ports = (row['ports'] as List? ?? []).map((p) => Map<String, dynamic>.from(p as Map)).toList();
  return <String, dynamic>{
    'id': row['id'], 'name': row['name'], 'address': row['address'],
    'city': row['city'], 'operator': row['operator_name'],
    'latitude': row['latitude'], 'longitude': row['longitude'],
    'powerLabel': ports.isEmpty ? 'Power not listed' : '${ports.first['power_kw']} kW (virtual)',
    'connector': ports.map((p) => p['connector']).toSet().join(', '),
    'source': 'ChargeSpot virtual network',
    'virtualPorts': ports, 'managed': true, 'archived': row['archived'],
  };
}
