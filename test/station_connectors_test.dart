import 'package:chargespot/core/services/station_connectors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('OSM connector names are normalized without confusing CCS2 with AC', () {
    final station = {
      'connector': StationConnectors.fromOsmTags({
        'socket:type2_combo': '2',
        'socket:type2_combo:output': '150 kW',
        'socket:type2': '0',
        'socket:chademo': 'no',
        'socket:output': '150 kW',
      }),
    };
    expect(StationConnectors.label(station), 'CCS2');
    expect(StationConnectors.matches(station, 'CCS2'), isTrue);
    expect(StationConnectors.matches(station, 'Type 2'), isFalse);
    expect(StationConnectors.matches(station, 'CHAdeMO'), isFalse);
  });

  test('multiple real connector types match independently', () {
    final station = {
      'connector': StationConnectors.fromOsmTags({
        'socket:type2_combo': '1',
        'socket:type2': 'yes',
        'connector:chademo': '1',
        'charging_station:connector:nacs': '1',
      }),
    };
    for (final type in ['CCS2', 'Type 2', 'CHAdeMO', 'Tesla / NACS']) {
      expect(StationConnectors.matches(station, type), isTrue, reason: type);
    }
    expect(StationConnectors.isListed(station), isTrue);
    expect(StationConnectors.label(station), 'CCS2, Type 2, CHAdeMO, Tesla / NACS');
  });

  test('aliases match the same type and CCS1 is not CCS2', () {
    for (final alias in ['CCS Combo 2', 'type2_combo', 'combo2', 'ccs2']) {
      expect(StationConnectors.matches({'connector': alias}, 'CCS2'), isTrue);
    }
    expect(StationConnectors.matches({'connector': 'CCS1'}, 'CCS2'), isFalse);
    expect(StationConnectors.matches({'connector': 'Mennekes'}, 'Type 2'), isTrue);
  });

  test('unverified displayed suggestions are searchable and stable', () {
    final station = <String, dynamic>{
      'id': 'osm-node-123',
      'name': 'EVIQ station',
      'connector': ' ',
      'distanceMeters': 500,
    };
    expect(StationConnectors.isListed(station), isFalse);
    expect(StationConnectors.label(station), 'CCS2');
    expect(filterStations([station], connector: 'CCS2'), [station]);
    expect(filterStations([station], query: 'CCS2'), [station]);
    expect(filterStations([station], connector: 'Type 2'), isEmpty);
    final unnamed = {'id': 'osm-node-456', 'name': 'EV station'};
    final label = StationConnectors.label(unnamed);
    expect(StationConnectors.label({...unnamed}), label);
    final supplied = {'connector': '', 'suggestedConnector': 'CCS2 / Type 2 (AC)'};
    expect(StationConnectors.matches(supplied, 'CCS2'), isTrue);
    expect(StationConnectors.matches(supplied, 'Type 2'), isTrue);
  });

  test('listing wins over a suggestion', () {
    final station = {'connector': 'type2', 'suggestedConnector': 'CCS2'};
    expect(StationConnectors.label(station), 'Type 2');
    expect(StationConnectors.matches(station, 'CCS2'), isFalse);
  });

  test('distance, connector and text filters combine and reset', () {
    final nearAc = <String, dynamic>{
      'name': 'Mall',
      'connector': 'Type 2',
      'distanceMeters': 3000,
    };
    final nearDc = <String, dynamic>{
      'name': 'Mall EVIQ',
      'connector': 'CCS2',
      'distanceMeters': 10000,
    };
    final farDc = <String, dynamic>{
      'name': 'Mall DC',
      'connector': 'CCS2',
      'distanceMeters': 15000,
    };
    final stations = [nearAc, nearDc, farDc];
    expect(filterStations(stations), stations);
    expect(filterStations(stations, connector: 'CCS2'), [nearDc, farDc]);
    expect(filterStations(stations, distance: '10 km'), [nearAc, nearDc]);
    expect(filterStations(stations, connector: 'CCS2', distance: '10 km', query: 'mall'), [nearDc]);
    expect(filterStations(stations, connector: 'CCS2', distance: '20 km', query: 'dc'), [farDc]);
    expect(filterStations(stations, connector: 'CHAdeMO'), isEmpty);
  });
}
