import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/bookings/bookings_bloc.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/data/repositories.dart';

class _Bookings implements BookingsSource {
  @override
  Future<List<Booking>?> fetch() async => null;

  @override
  Future<Booking?> add(Booking booking) async => booking;
}

void main() {
  test('clearing forgets the previous account\'s bookings', () async {
    final bloc = BookingsBloc(repository: _Bookings())
      ..add(
        const BookingAdded(
          Booking(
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
        ),
      );
    await pumpEventQueue();
    expect(bloc.state.items, hasLength(1));

    bloc.add(const BookingsCleared());
    await pumpEventQueue();
    expect(bloc.state.items, isEmpty);
    await bloc.close();
  });
}
