import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/core/validators.dart';

void main() {
  test('an email needs a name, a domain and an ending', () {
    expect(validateEmail('asha@example.com'), isNull);
    for (final bad in ['', '@', 'asha@', 'asha@example', 'a b@example.com']) {
      expect(validateEmail(bad), isNotNull, reason: bad);
    }
  });

  test('an Indian mobile number has ten digits and starts 6 to 9', () {
    expect(validateMobile('+91', '9876543210'), isNull);
    expect(validateMobile('+91', '09876543210'), isNull);
    for (final bad in ['', '12345', '5876543210', '98765432101']) {
      expect(validateMobile('+91', bad), isNotNull, reason: bad);
    }
  });

  test('other countries accept seven to twelve digits', () {
    expect(validateMobile('+44', '7911123456'), isNull);
    expect(validateMobile('+44', '12345'), isNotNull);
  });

  test('a phone number needs ten digits', () {
    expect(validatePhone('98765 43210'), isNull);
    expect(validatePhone('+91 98765-43210'), isNull);
    for (final bad in ['', 'abcdefghij', '12345', '98765abc43210']) {
      expect(validatePhone(bad), isNotNull, reason: bad);
    }
  });
}
