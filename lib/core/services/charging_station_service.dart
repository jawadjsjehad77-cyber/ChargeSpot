import 'dart:async';
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class ChargingStationService {
  static const _endpoint = 'https://overpass-api.de/api/interpreter';
  static const _userAgent =
      'ChargeSpot/1.0 (+https://github.com/jawadjsjehad77-cyber/ChargeSpot)';

  Future<Position> currentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception(
        'Location services are turned off on your device. Turn on GPS/location services and try again.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception(
        'ChargeSpot does not have location permission. Allow location access for ChargeSpot in your device settings.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is blocked for ChargeSpot. Open app settings and allow location access.',
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );
    } on TimeoutException {
      final lastPosition = await Geolocator.getLastKnownPosition();
      if (lastPosition != null) return lastPosition;
      rethrow;
    } on LocationServiceDisabledException {
      throw Exception(
        'Location services were turned off. Turn on GPS/location services and try again.',
      );
    } on PermissionDeniedException {
      final updatedPermission = await Geolocator.requestPermission();
      if (updatedPermission == LocationPermission.denied ||
          updatedPermission == LocationPermission.deniedForever) {
        throw Exception(
          'ChargeSpot cannot access your location. Check the app location permission in device settings.',
        );
      }
      return Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );
    }
  }

  Future<List<Map<String, dynamic>>> nearbyStations({
    double radiusMeters = 30000,
  }) async {
    final position = await currentPosition();
    final query =
        '[out:json][timeout:25];(node["amenity"="charging_station"](around:${radiusMeters.round()},${position.latitude},${position.longitude});way["amenity"="charging_station"](around:${radiusMeters.round()},${position.latitude},${position.longitude});relation["amenity"="charging_station"](around:${radiusMeters.round()},${position.latitude},${position.longitude}););out center tags;';
    final response = await http
        .post(
          Uri.parse(_endpoint),
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            'Accept': 'application/json',
            'User-Agent': _userAgent,
          },
          body: {'data': query},
        )
        .timeout(const Duration(seconds: 35));
    if (response.statusCode != 200) {
      throw Exception(
        'The charging-station directory is temporarily unavailable (HTTP ${response.statusCode}). Try again.',
      );
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final elements = (decoded['elements'] as List<dynamic>? ?? []);
    final stations = <Map<String, dynamic>>[];
    for (final raw in elements) {
      final item = Map<String, dynamic>.from(raw as Map);
      final tags = Map<String, dynamic>.from((item['tags'] as Map?) ?? {});
      final center = item['center'] as Map?;
      final lat = (item['lat'] ?? center?['lat']) as num?;
      final lon = (item['lon'] ?? center?['lon']) as num?;
      if (lat == null || lon == null) continue;
      final station = <String, dynamic>{
        'id': 'osm-${item['type']}-${item['id']}',
        'name': tags['name'] ?? tags['operator'] ?? 'EV charging station',
        'address': [
          tags['addr:street'],
          tags['addr:housenumber'],
          tags['addr:city'],
        ].where((v) => v != null && v.toString().isNotEmpty).join(', '),
        'city': tags['addr:city'] ?? '',
        'operator': tags['operator'] ?? 'Not specified',
        'powerLabel':
            tags['socket:output'] ??
            tags['charging_station:output'] ??
            'Power not listed',
        'connector': tags.keys
            .where((k) => k.startsWith('socket:') && k != 'socket:output')
            .map((k) => k.replaceFirst('socket:', ''))
            .join(', '),
        'latitude': lat.toDouble(),
        'longitude': lon.toDouble(),
        'source': 'OpenStreetMap',
        'sourceUrl':
            'https://www.openstreetmap.org/${item['type']}/${item['id']}',
        'operatorUrl': '',
      };
      station['distanceMeters'] = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        lat.toDouble(),
        lon.toDouble(),
      );
      stations.add(station);
    }
    stations.sort(
      (a, b) => (a['distanceMeters'] as double).compareTo(
        b['distanceMeters'] as double,
      ),
    );
    return stations;
  }

  static String distanceLabel(num meters) => meters >= 1000
      ? '${(meters / 1000).toStringAsFixed(1)} km away'
      : '${meters.round()} m away';
}
