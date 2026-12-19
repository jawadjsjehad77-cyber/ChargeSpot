import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'station_connectors.dart';
import 'app_repository.dart';
import 'virtual_station_directory.dart';

class ChargingStationService {
  // Asia's regional extract is a better fit for ChargeSpot's Saudi Arabia users.
  // The global instance is retained as a fallback when the regional service is busy.
  static const _endpoints = [
    'https://ovp.dresel.systems/api-as/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];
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

    // Reuse a recent, accurate device fix immediately to avoid making
    // the user wait for a fresh GPS lock on every screen visit.
    final lastPosition = await Geolocator.getLastKnownPosition();
    if (lastPosition != null) {
      final ageSeconds = DateTime.now()
          .difference(lastPosition.timestamp)
          .inSeconds
          .abs();
      if (ageSeconds <= 120 && lastPosition.accuracy <= 100) {
        return lastPosition;
      }
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } on TimeoutException {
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
          timeLimit: Duration(seconds: 10),
        ),
      );
    }
  }

  Future<List<Map<String, dynamic>>> nearbyStations({
    double radiusMeters = 30000,
  }) async {
    final position = await currentPosition();
    List<Map<String, dynamic>>? catalogue;
    try {
      catalogue = await AppRepository().catalog();
    } catch (_) {
      // The OSM directory remains usable if the virtual network is unavailable.
    }
    // Overpass recommends bounding-box filters for faster spatial lookups.
    // Filter the returned corner points by exact radius after calculating distance.
    final latitudeDelta = radiusMeters / 111320;
    final longitudeDelta =
        radiusMeters / (111320 * math.cos(position.latitude * math.pi / 180));
    final south = position.latitude - latitudeDelta;
    final north = position.latitude + latitudeDelta;
    final west = position.longitude - longitudeDelta;
    final east = position.longitude + longitudeDelta;
    final query =
        '[out:json][timeout:15];nwr["amenity"="charging_station"]($south,$west,$north,$east);out center tags;';

    http.Response? response;
    Object? lastFailure;
    for (final endpoint in _endpoints) {
      try {
        final candidate = await http
            .post(
              Uri.parse(endpoint),
              headers: {
                'Content-Type':
                    'application/x-www-form-urlencoded; charset=UTF-8',
                'Accept': 'application/json',
                'User-Agent': _userAgent,
              },
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 12));
        if (candidate.statusCode == 200) {
          response = candidate;
          break;
        }
        lastFailure =
            'HTTP ${candidate.statusCode} from the OpenStreetMap station service';
      } catch (error) {
        lastFailure = error;
      }
    }
    if (response == null && (catalogue == null || catalogue.isEmpty)) {
      throw Exception(
        'The charging-station directory is temporarily unavailable. ${lastFailure ?? 'Try again.'}',
      );
    }
    final decoded = response == null ? <String, dynamic>{} : jsonDecode(response.body) as Map<String, dynamic>;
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
        'connector': StationConnectors.fromOsmTags(tags),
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
      final distanceMeters = station['distanceMeters'] as double;
      if (distanceMeters <= radiusMeters) stations.add(station);
    }
    if (catalogue == null) {
      for (final station in stations) {
        station['catalogUnavailable'] = true;
      }
    } else {
      for (final row in catalogue) {
        final managed = catalogStation(row);
        final previous = stations.indexWhere((station) => station['id'] == managed['id']);
        final original = previous < 0 ? <String, dynamic>{} : stations.removeAt(previous);
        if (managed['archived'] == true) continue;
        final lat = managed['latitude'] as num;
        final lon = managed['longitude'] as num;
        final meters = Geolocator.distanceBetween(position.latitude,position.longitude,lat.toDouble(),lon.toDouble());
        if (meters <= radiusMeters) {
          stations.add({...original, ...managed, 'distanceMeters': meters});
        }
      }
    }
    stations.sort(
      (a, b) => (a['distanceMeters'] as double).compareTo(
        b['distanceMeters'] as double,
      ),
    );
    return stations;
  }


  /// Loads the complete Saudi Arabia charging-station directory rather than
  /// limiting the administrator dashboard to stations near the device GPS.
  Future<List<Map<String, dynamic>>> saudiStations() async {
    const query =
        '[out:json][timeout:30];nwr["amenity"="charging_station"](16.0,34.0,32.2,56.0);out center tags;';
    Object? lastFailure;
    for (final endpoint in _endpoints) {
      try {
        final response = await http
            .post(
              Uri.parse(endpoint),
              headers: {
                'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
                'Accept': 'application/json',
                'User-Agent': _userAgent,
              },
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 35));
        if (response.statusCode != 200) {
          lastFailure = 'HTTP ${response.statusCode} from the station directory';
          continue;
        }
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final elements = decoded['elements'] as List<dynamic>? ?? [];
        final stations = <Map<String, dynamic>>[];
        for (final raw in elements) {
          final item = Map<String, dynamic>.from(raw as Map);
          final tags = Map<String, dynamic>.from((item['tags'] as Map?) ?? {});
          final center = item['center'] as Map?;
          final lat = (item['lat'] ?? center?['lat']) as num?;
          final lon = (item['lon'] ?? center?['lon']) as num?;
          if (lat == null || lon == null) continue;
          stations.add({
            'id': 'osm-${item['type']}-${item['id']}',
            'name': tags['name'] ?? tags['operator'] ?? 'EV charging station',
            'address': [
              tags['addr:street'],
              tags['addr:housenumber'],
              tags['addr:city'],
            ].where((v) => v != null && v.toString().isNotEmpty).join(', '),
            'city': tags['addr:city'] ?? '',
            'operator': tags['operator'] ?? 'Not specified',
            'powerLabel': tags['socket:output'] ??
                tags['charging_station:output'] ?? 'Power not listed',
            'connector': StationConnectors.fromOsmTags(tags),
            'latitude': lat.toDouble(),
            'longitude': lon.toDouble(),
            'source': 'OpenStreetMap',
            'sourceUrl': 'https://www.openstreetmap.org/${item['type']}/${item['id']}',
            'operatorUrl': '',
          });
        }
        return stations;
      } catch (error) {
        lastFailure = error;
      }
    }
    throw Exception('The Saudi charging-station directory is temporarily unavailable. ${lastFailure ?? 'Try again.'}');
  }

  Future<String> locationName(Position position) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': position.latitude.toString(),
        'lon': position.longitude.toString(),
        'zoom': '16',
        'addressdetails': '1',
        'accept-language': 'en',
      });
      final response = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Accept-Language': 'en',
              'User-Agent': _userAgent,
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final address = decoded['address'] as Map<String, dynamic>? ?? {};
        final parts =
            [
                  address['neighbourhood'],
                  address['suburb'],
                  address['city_district'],
                  address['city'],
                  address['town'],
                  address['village'],
                ]
                .where((value) => value != null && value.toString().isNotEmpty)
                .map((value) => value.toString())
                .toList();
        if (parts.isNotEmpty) return parts.toSet().take(3).join(', ');
        final displayName = decoded['display_name']?.toString();
        if (displayName != null && displayName.isNotEmpty) {
          return displayName.split(',').take(3).join(',').trim();
        }
      }
    } catch (_) {
      // Keep the location card useful even if reverse geocoding is unavailable.
    }
    return 'Current location · ${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
  }

  static String distanceLabel(num meters) => meters >= 1000
      ? '${(meters / 1000).toStringAsFixed(1)} km away'
      : '${meters.round()} m away';
}
