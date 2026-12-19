import 'package:chargespot/core/services/station_connectors.dart';
import 'package:chargespot/core/services/virtual_station_directory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final station = <String, dynamic>{
    'id': 'osm-node-1', 'name': 'Station A', 'connector': 'CCS2, Type 2',
    'distanceMeters': 1000, 'virtualPorts': [
      {'connector': 'CCS2', 'price_per_kwh': 1.5, 'availability': 'occupied'},
      {'connector': 'Type 2', 'price_per_kwh': 0.8, 'availability': 'available'},
    ],
  };
  test('price, availability and connector refer to the same virtual port', () {
    expect(filterStations([station], connector: 'CCS2', price: 'Under SAR 1'), isEmpty);
    expect(filterStations([station], connector: 'CCS2', availability: 'Available'), isEmpty);
    expect(filterStations([station], connector: 'Type 2', price: 'Under SAR 1', availability: 'Available'), [station]);
    expect(filterStations([station], price: 'Under SAR 2'), [station]);
  });
  test('unknown catalogue state cannot be represented as available', () {
    final unknown = {'name': 'Station', 'connector': 'CCS2', 'catalogUnavailable': true};
    expect(virtualPorts(unknown), isEmpty);
    expect(filterStations([unknown], availability: 'Available'), isEmpty);
  });
  test('unmapped station gets a clearly simulated virtual tariff', () {
    final fallback = {'id': 'osm-node-2', 'connector': 'CCS2'};
    expect(virtualPorts(fallback).single['price_per_kwh'], 1.0);
    expect(virtualPriceLabel(fallback), contains('simulated'));
  });
}
