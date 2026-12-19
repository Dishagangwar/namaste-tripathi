import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/bookings/bookings_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/features/bookings/bookings_screen.dart';

class _NoBookings implements BookingsSource {
  @override
  Future<List<Booking>?> fetch() async => const [];

  @override
  Future<Booking?> add(Booking booking) async => booking;
}

void main() {
  testWidgets('an empty list says so', (tester) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => BookingsBloc(repository: _NoBookings()),
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: BookingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('No bookings yet'), findsOneWidget);
    expect(find.text('Traveler Tip'), findsNothing);
  });
}
