import 'package:flutter_test/flutter_test.dart';
import 'package:chargespot/core/validators/input_validators.dart';

void main() {
  test('name rejects digits', () {
    expect(InputValidators.name('Alex2'), isNotNull);
  });
  test('name accepts alphabetic names', () {
    expect(InputValidators.name('Alex Morgan'), isNull);
  });
  test('email rejects malformed addresses', () {
    expect(InputValidators.email('not-an-email'), isNotNull);
  });
  test('password requires letters and digits', () {
    expect(InputValidators.password('password'), isNotNull);
    expect(InputValidators.password('chargespot1'), isNull);
  });
}
