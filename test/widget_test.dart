import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chargespot/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ChargeSpot shows the Figma sign-in screen for a new user', (
    tester,
  ) async {
    await tester.pumpWidget(const ChargeSpotApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.textContaining('Charge smarter.'), findsOneWidget);
  });
}
