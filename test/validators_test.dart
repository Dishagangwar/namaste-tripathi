import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/core/validators.dart';

void main() {
  test('an email needs a name, a domain and an ending', () {
    expect(validateEmail('asha@example.com'), isNull);
    for (final bad in ['', '@', 'asha@', 'asha@example', 'a b@example.com']) {
      expect(validateEmail(bad), isNotNull, reason: bad);
    }
  });

  test('a phone number needs ten digits', () {
    expect(validatePhone('98765 43210'), isNull);
    expect(validatePhone('+91 98765-43210'), isNull);
    for (final bad in ['', 'abcdefghij', '12345', '98765abc43210']) {
      expect(validatePhone(bad), isNotNull, reason: bad);
    }
  });
}
