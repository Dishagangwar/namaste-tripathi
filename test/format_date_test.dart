import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/core/theme.dart';

void main() {
  test('dates read as month, day and year', () {
    expect(formatDate(DateTime(2026, 11, 21)), 'Nov 21, 2026');
    expect(formatDate(DateTime(2027, 1, 5, 23, 59)), 'Jan 5, 2027');
  });

  test('short dates are upper case without the year', () {
    expect(shortDate(DateTime(2026, 11, 21)), 'NOV 21');
  });

  test('the date inside formatWhen matches', () {
    final at = DateTime(2026, 12, 25, 9, 5);
    expect(formatWhen(at), startsWith(formatDate(at)));
  });
}
