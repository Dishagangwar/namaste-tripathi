import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/core/validators.dart';

void main() {
  positiveTests();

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

void positiveTests() {
  group('validatePositive', () {
    test('accepts numbers above zero', () {
      expect(validatePositive('250', 'x'), isNull);
      expect(validatePositive(' 99.5 ', 'x'), isNull);
    });

    test('refuses blanks, zero, negatives, NaN and hex', () {
      for (final v in [null, '', ' ', '0', '-3', 'NaN', '0x10', 'abc']) {
        expect(validatePositive(v, 'bad'), 'bad', reason: '$v');
      }
    });

    test('refuses anything above the maximum', () {
      expect(
        validatePositive('1000001', 'x', max: 1000000),
        'That is too large',
      );
      expect(validatePositive('Infinity', 'x', max: 10), 'That is too large');
    });

    test('whole numbers only when asked', () {
      expect(validatePositive('30', 'bad', whole: true), isNull);
      expect(validatePositive('30.5', 'bad', whole: true), 'bad');
    });
  });
}
