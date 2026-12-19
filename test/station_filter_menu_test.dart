// ignore_for_file: deprecated_member_use
import 'package:chargespot/features/home/station_filter_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('filter dots show active selections and toggle off in place', (
    tester,
  ) async {
    var connector = 'All';
    var distance = 'Any';

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            appBar: AppBar(
              actions: [
                StationFilterMenu(
                  connector: connector,
                  distance: distance,
                  onConnectorChanged: (value) =>
                      setState(() => connector = value),
                  onDistanceChanged: (value) =>
                      setState(() => distance = value),
                  onReset: () => setState(() {
                    connector = 'All';
                    distance = 'Any';
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Future<void> tapOption(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    Finder dot(String label) =>
        find.byKey(ValueKey('station-filter-dot-$label'));

    await tester.tap(find.byTooltip('Filter stations'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.circle), findsNothing);

    await tapOption('Connector: CCS2');
    expect(connector, 'CCS2');
    expect(dot('Connector: CCS2'), findsOneWidget);

    await tapOption('Distance: within 10 km');
    expect(distance, '10 km');
    expect(dot('Connector: CCS2'), findsOneWidget);
    expect(dot('Distance: within 10 km'), findsOneWidget);

    await tapOption('Connector: CCS2');
    expect(connector, 'All');
    expect(dot('Connector: CCS2'), findsNothing);
    expect(dot('Distance: within 10 km'), findsOneWidget);

    await tapOption('Distance: within 10 km');
    expect(distance, 'Any');
    expect(find.byIcon(Icons.circle), findsNothing);

    await tapOption('Connector: Type 2');
    await tapOption('Connector: CHAdeMO');
    expect(connector, 'CHAdeMO');
    expect(dot('Connector: Type 2'), findsNothing);
    expect(dot('Connector: CHAdeMO'), findsOneWidget);

    await tapOption('Distance: within 20 km');
    await tapOption('Reset filters');
    expect(connector, 'All');
    expect(distance, 'Any');
    expect(find.byIcon(Icons.circle), findsNothing);
  });
}
