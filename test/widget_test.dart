import 'package:flutter_test/flutter_test.dart';
import 'package:chargespot/main.dart';

void main() {
  testWidgets(
    'ChargeSpot explains Supabase setup before credentials are configured',
    (tester) async {
      await tester.pumpWidget(const ChargeSpotApp(configured: false));
      await tester.pumpAndSettle();
      expect(find.text('Connect your Supabase project'), findsOneWidget);
      expect(find.textContaining('SUPABASE_URL'), findsOneWidget);
    },
  );
}
