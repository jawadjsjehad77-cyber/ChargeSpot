import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chargespot/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ChargeSpot opens onboarding for a new demo user', (
    tester,
  ) async {
    await tester.pumpWidget(const ChargeSpotApp());
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(find.textContaining('Charge smarter.'), findsOneWidget);
  });
}
