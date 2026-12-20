import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/core/theme.dart';

void main() {
  test('one is singular, everything else is not', () {
    expect(plural(1, 'night'), '1 night');
    expect(plural(2, 'night'), '2 nights');
    expect(plural(0, 'Child', 'Children'), '0 Children');
  });
}
