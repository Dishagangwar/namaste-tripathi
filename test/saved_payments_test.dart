import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/preferences/preferences_cubit.dart';

void main() {
  test('the same UPI ID or card is kept once', () {
    final cubit = PreferencesCubit();
    cubit
      ..addUpi('asha@okbank')
      ..addUpi(' asha@okbank ')
      ..addCard('4242 4242 4242 4242')
      ..addCard('4242424242424242');

    expect(cubit.state.payments, hasLength(2));
    cubit.close();
  });
}
