import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/bookings/bookings_bloc.dart';
import 'package:namaste_tripathi/bloc/config/config_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/features/bookings/booking_summary_screen.dart';
import 'package:namaste_tripathi/features/bookings/bookings_screen.dart';

class _OneBooking implements BookingsSource {
  static const booking = Booking(
    id: 'b1',
    title: 'The Obsidian Grill',
    subtitle: '2 items',
    kind: 'Food Order',
    when: 'Dec 4, 2026',
    status: BookingStatus.processing,
    image: 'assets/images/missing.jpg',
  );

  @override
  Future<List<Booking>?> fetch() async => const [booking];

  @override
  Future<Booking?> add(Booking booking) async => booking;
}

void main() {
  testWidgets('View Details opens the booking', (tester) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => BookingsBloc(repository: _OneBooking())),
          BlocProvider(create: (_) => ConfigBloc()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: BookingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('View Details'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Details'));
    await tester.pumpAndSettle();

    expect(find.byType(BookingSummaryScreen), findsOneWidget);
    expect(find.text('2 items'), findsOneWidget);
  });
}
