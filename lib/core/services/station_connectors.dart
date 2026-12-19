/// Shared connector labels for the station list, details and search filters.
class StationConnectors {
  static const _typicalTypes = ['CCS2', 'Type 2', 'CCS2 / Type 2'];

  static String _canonical(String value) {
    final compact = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    switch (compact) {
      case 'ccs':
      case 'ccs2':
      case 'ccscombo2':
      case 'ccscombo':
      case 'combo2':
      case 'type2combo':
      case 'type2ccs':
      case 'iec62196type2combo':
        return 'CCS2';
      case 'ccs1':
      case 'combo1':
      case 'type1combo':
      case 'ccscombo1':
        return 'CCS1';
      case 'type2':
      case 'type2ac':
      case 'mennekes':
      case 'iec62196type2':
        return 'Type 2';
      case 'chademo':
        return 'CHAdeMO';
      case 'tesla':
      case 'nacs':
      case 'teslasupercharger':
      case 'tesladestination':
      case 'teslaconnectornacs':
      case 'saej3400':
      case 'j3400':
        return 'Tesla / NACS';
      default:
        return value.trim();
    }
  }

  static Set<String> _types(String? raw) {
    return (raw ?? '')
        .split(RegExp(r'[,;/|]'))
        .map((value) => _canonical(value.trim()))
        .where((value) => value.isNotEmpty)
        .toSet();
  }

  /// Only base connector tags with a present socket count/flag are listings.
  /// Metadata such as socket:type2:output is not a separate connector.
  static String fromOsmTags(Map<String, dynamic> tags) {
    final connectors = <String>{};
    for (final entry in tags.entries) {
      final match = RegExp(
        r'^(?:socket:|connector:|charging_station:connector:)([^:]+)$',
      ).firstMatch(entry.key);
      if (match == null) continue;
      final key = match.group(1)!;
      if (const ['output', 'voltage', 'current', 'count', 'capacity']
          .contains(key)) {
        continue;
      }
      final value = entry.value?.toString().trim().toLowerCase() ?? '';
      if (const ['', 'no', 'false', 'none', 'unknown', 'not specified']
          .contains(value)) {
        continue;
      }
      final count = num.tryParse(value);
      if (count != null && count <= 0) continue;
      if (key == 'type') {
        connectors.addAll(_types(value));
      } else {
        connectors.add(_canonical(key));
      }
    }
    return connectors.join(', ');
  }

  static bool isListed(Map<String, dynamic> station) =>
      _types(station['connector']?.toString()).isNotEmpty;

  /// Preserve the app's existing typical-connector suggestions for unmapped
  /// stations, but make them stable across filtering, refresh and entry points.
  static String _suggestion(Map<String, dynamic> station) {
    final name = '${station['name'] ?? ''} ${station['operator'] ?? ''}'
        .toLowerCase();
    if (name.contains('tesla') ||
        name.contains('electromin') ||
        name.contains('eviq')) {
      return 'CCS2';
    }
    final supplied = station['suggestedConnector']?.toString().trim() ?? '';
    if (supplied.isNotEmpty) return supplied;
    final key = station['id']?.toString() ?? name;
    final seed = key.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
    return _typicalTypes[seed % _typicalTypes.length];
  }

  static String label(Map<String, dynamic> station) {
    final raw = isListed(station)
        ? station['connector']?.toString()
        : _suggestion(station);
    return _types(raw).join(', ');
  }

  static bool matches(Map<String, dynamic> station, String filter) {
    if (filter == 'All') return true;
    return _types(label(station)).contains(_canonical(filter));
  }
}

/// Apply each active filter together, retaining the original distance order.
List<Map<String, dynamic>> filterStations(
  List<Map<String, dynamic>> stations, {
  String query = '',
  String connector = 'All',
  String distance = 'Any',
  String price = 'Any',
  String availability = 'Any',
}) {
  final search = query.trim().toLowerCase();
  final maxDistance = switch (distance) {
    '10 km' => 10000,
    '20 km' => 20000,
    _ => null,
  };
  return stations.where((station) {
    final matchesQuery = [
      station['name'],
      station['address'],
      station['city'],
      station['operator'],
      station['connector'],
      StationConnectors.label(station),
    ].any((value) => (value ?? '').toString().toLowerCase().contains(search));
    final meters = station['distanceMeters'];
    final matchesDistance = maxDistance == null ||
        (meters is num && meters <= maxDistance);
    final raw = station['virtualPorts'];
    final ports = raw is List
        ? raw
        : station['catalogUnavailable'] == true
            ? []
            : [{'connector': StationConnectors.label(station), 'price_per_kwh': 1.0, 'availability': 'available'}];
    final constrained = price != 'Any' || availability != 'Any';
    final maxPrice = price == 'Under SAR 1' ? 1.0 : price == 'Under SAR 2' ? 2.0 : null;
    final matchesPort = !constrained || ports.any((port) {
      final item = Map<String, dynamic>.from(port as Map);
      final rate = item['price_per_kwh'];
      return StationConnectors.matches(item, connector) &&
          (maxPrice == null || (rate is num && rate <= maxPrice)) &&
          (availability == 'Any' || item['availability'] == 'available');
    });
    return matchesQuery &&
        StationConnectors.matches(station, connector) &&
        matchesDistance && matchesPort;
  }).toList();
}
