import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/bookings/bookings_bloc.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/data/repositories.dart';

class _Refusing implements BookingsSource {
  @override
  Future<List<Booking>?> fetch() async => null;

  @override
  Future<Booking?> add(Booking booking) async => null;
}

void main() {
  test('a refused booking is reported and not listed', () async {
    final bloc = BookingsBloc(repository: _Refusing());
    final saved = Completer<bool>();

    bloc.add(
      BookingAdded(
        const Booking(
          id: 'b1',
          title: 'Stay',
          subtitle: 'Room',
          kind: 'Luxury Stay',
          when: 'Tomorrow',
          status: BookingStatus.confirmed,
          image: '',
          location: 'Noida',
          reference: '#AB-1',
        ),
        result: saved,
      ),
    );

    expect(await saved.future, isFalse);
    await pumpEventQueue();
    expect(bloc.state.items, isEmpty);
    await bloc.close();
  });
}
