import 'package:flutter_test/flutter_test.dart';
import 'package:chargespot/core/testing/saudi_station_data.dart';

void main() {
  test('Saudi station directory contains named operator locations', () {
    expect(DemoData.stations, isNotEmpty);
    expect(
      DemoData.stations.any((station) => station['name'] == 'ROSHN Front'),
      isTrue,
    );
    expect(
      DemoData.stations.any((station) => station['name'] == 'SASCO Aljazeera'),
      isTrue,
    );

    for (final station in DemoData.stations) {
      expect(station['id'], isA<String>());
      expect(station['name'], isA<String>());
      expect(station['city'], isA<String>());
      expect(station['operator'], isA<String>());
      expect(station['operatorUrl'], startsWith('https://'));
      expect(station['sourceUrl'], startsWith('https://'));
    }
  });

  test('station directory does not include fabricated demo station names', () {
    final names = DemoData.stations.map((station) => station['name']).toSet();
    expect(names, isNot(contains('Greenway Hub')));
    expect(names, isNot(contains('Riverside Charge')));
    expect(names, isNot(contains('Central Plaza')));
  });
}
