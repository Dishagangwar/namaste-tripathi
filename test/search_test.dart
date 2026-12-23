import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/core/search.dart';

void main() {
  test('case and stray spaces do not matter', () {
    expect(matchesQuery('pizza ', ['Pizza Palace']), isTrue);
    expect(matchesQuery(' PALACE', ['Pizza Palace']), isTrue);
    expect(matchesQuery('sushi', ['Pizza Palace', 'Italian']), isFalse);
  });

  test('nothing typed matches everything', () {
    expect(matchesQuery('', ['x']), isTrue);
    expect(matchesQuery('   ', ['x']), isTrue);
  });
}
