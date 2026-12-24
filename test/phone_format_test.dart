import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/data/remote/auth_repository.dart';

void main() {
  test('a phone number is sent in international form', () {
    const auth = AuthRepository();
    expect(auth.formatPhone('+91', '98765 43210'), '+919876543210');
    expect(auth.formatPhone('+91', '09876543210'), '+919876543210');
    expect(auth.formatPhone('91', '9876543210'), '+919876543210');
  });
}
