import 'package:flutter_test/flutter_test.dart';
import 'package:chargespot/main.dart';
void main(){testWidgets('ChargeSpot opens onboarding', (tester) async {await tester.pumpWidget(const ChargeSpotApp());await tester.pump(const Duration(milliseconds:800));expect(find.text('ChargeSpot'),findsOneWidget);expect(find.textContaining('Charge smarter.'),findsOneWidget);});}
