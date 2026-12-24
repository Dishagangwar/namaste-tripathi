import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_sources.dart';

import 'package:namaste_tripathi/bloc/bookings/bookings_bloc.dart';
import 'package:namaste_tripathi/bloc/cart/cart_bloc.dart';
import 'package:namaste_tripathi/bloc/config/config_bloc.dart';
import 'package:namaste_tripathi/bloc/orders/orders_bloc.dart';
import 'package:namaste_tripathi/bloc/rides/rides_bloc.dart';
import 'package:namaste_tripathi/bloc/session/session_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/backend.dart';

import 'support/mock_data.dart';

import 'package:namaste_tripathi/data/payments.dart';
import 'package:namaste_tripathi/features/biketaxi/bike_taxi_screen.dart';
import 'package:namaste_tripathi/features/food/payment_screen.dart';
import 'package:namaste_tripathi/main.dart';

void main() {
  // These cover the widgets, not a backend. Supabase mode short-circuits
  // without a key, so nothing is fetched and no timer is left pending.
  setUp(() => Backend.sources = const BackendSources());
  tearDown(() => Backend.sources = DemoSources());

  testWidgets('onboarding shows the sign-in options', (tester) async {
    await tester.pumpWidget(const NamasteTripathiApp());
    await tester.pump();

    expect(find.text('Continue with OTP'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('OTP path reaches the mobile number screen', (tester) async {
    await tester.pumpWidget(const NamasteTripathiApp());
    await tester.pump();

    await tester.tap(find.text('Continue with OTP'));
    await tester.pumpAndSettle();

    expect(find.text('Enter Your Mobile Number'), findsOneWidget);
  });

  testWidgets('placing an order records it and files an itinerary entry', (
    tester,
  ) async {
    // Supabase mode with no key, so every repository short-circuits: this
    // test is about the wiring from the button to the blocs.
    //
    // These are not closed at the end: `Bloc.close()` waits on its event
    // queue, which never drains inside `testWidgets`' fake-async zone, so
    // awaiting it hangs the test rather than tidying up after it.
    final cart = CartBloc();
    // The screen waits for the order to be accepted before moving on.
    final orders = OrdersBloc(repository: _AcceptingOrders());
    final bookings = BookingsBloc(repository: _AcceptingBookings());

    final restaurant = kRestaurants.first;
    cart.add(CartItemAdded(restaurant.menu.first, restaurant));
    await cart.stream.first;

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cart),
          BlocProvider.value(value: orders),
          BlocProvider.value(value: bookings),
          BlocProvider(
            lazy: false,
            create: (_) =>
                SessionBloc()
                  ..add(const SessionLocationChanged('Home', '12 Raj Nagar')),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const PaymentScreen(
            gateway: MockPaymentGateway(delay: Duration.zero),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(orders.state.items, isEmpty);

    await tester.tap(find.text('Place Order'));
    await tester.pumpAndSettle();
    // The mock checkout asks for the UPI details first; no order yet.
    expect(orders.state.items, isEmpty);
    await tester.tap(find.textContaining('Pay ₹'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // The accepted order is on the list, and the tracker is showing it.
    expect(orders.state.items, hasLength(1));
    expect(orders.state.latest?.restaurantName, restaurant.name);
    expect(orders.state.latest?.lines.single.name, restaurant.menu.first.name);

    // And it shows up as an itinerary entry, not only in order history.
    expect(bookings.state.items.first.kind, 'Food Order');

    // The basket is emptied behind it. Asserted on the state rather than
    // awaited on the stream: the handler runs during the pump above, so a
    // listener added here would wait for an emission that already happened.
    expect(cart.state.isEmpty, isTrue);

    // Let the replacement route finish before looking for the tracker.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Order Placed\nSuccessfully!'), findsOneWidget);
    // The reference shown is the one that was stored.
    expect(find.textContaining('ORDER ID:'), findsOneWidget);
  });

  testWidgets('a declined payment keeps the basket and places no order', (
    tester,
  ) async {
    final cart = CartBloc();
    final orders = OrdersBloc();
    final bookings = BookingsBloc();
    final restaurant = kRestaurants.first;
    cart.add(CartItemAdded(restaurant.menu.first, restaurant));
    await cart.stream.first;

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cart),
          BlocProvider.value(value: orders),
          BlocProvider.value(value: bookings),
          BlocProvider(
            lazy: false,
            create: (_) =>
                SessionBloc()
                  ..add(const SessionLocationChanged('Home', '12 Raj Nagar')),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const PaymentScreen(
            gateway: MockPaymentGateway(delay: Duration.zero),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Place Order'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'fail@upi');
    await tester.tap(find.textContaining('Pay ₹'));
    await tester.pumpAndSettle();

    expect(
      find.text('The UPI payment was declined by your bank.'),
      findsOneWidget,
    );
    expect(orders.state.items, isEmpty);
    expect(cart.state.isEmpty, isFalse);
  });

  testWidgets('a refused order keeps the basket and books nothing', (
    tester,
  ) async {
    final cart = CartBloc();
    final orders = OrdersBloc(repository: _RefusingOrders());
    final bookings = BookingsBloc();
    final restaurant = kRestaurants.first;
    cart.add(CartItemAdded(restaurant.menu.first, restaurant));
    await cart.stream.first;

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cart),
          BlocProvider.value(value: orders),
          BlocProvider.value(value: bookings),
          BlocProvider(
            lazy: false,
            create: (_) =>
                SessionBloc()
                  ..add(const SessionLocationChanged('Home', '12 Raj Nagar')),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const PaymentScreen(
            gateway: MockPaymentGateway(delay: Duration.zero),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Place Order'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Pay ₹'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not place your order'), findsOneWidget);
    expect(find.text('Order Placed\nSuccessfully!'), findsNothing);
    expect(orders.state.items, isEmpty);
    expect(bookings.state.items, isEmpty);
    expect(cart.state.isEmpty, isFalse);
  });

  testWidgets('the bike taxi screen reads its ride classes from config', (
    tester,
  ) async {
    final rides = RidesBloc(repository: _AcceptingRides());

    // The screen asks for its route estimate through the backend.
    Backend.sources = DemoSources();
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: rides),
          BlocProvider(
            create: (_) =>
                ConfigBloc(repository: DemoSources().config())
                  ..add(const ConfigRequested()),
          ),
          BlocProvider(
            create: (_) => SessionBloc()
              ..add(
                const SessionLocationChanged(
                  'Home',
                  'Raj Nagar Extension',
                  latitude: 28.7,
                  longitude: 77.4,
                ),
              ),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: BikeTaxiScreen(onBack: () {})),
        ),
      ),
    );
    // Long enough for the fake server's simulated latency.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    await tester.enterText(find.byType(TextField).first, 'Sector 62, Noida');
    await tester.pump();

    // No fare is quoted until there is a real distance to price.
    expect(find.text('Confirm ride'), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump();

    // The classes, and a fare computed from the served price per km.
    expect(find.text('Bike taxi'), findsWidgets);
    expect(find.text('E-rickshaw'), findsOneWidget);
    expect(find.text(rupees(kRideOptions.first.fareFor(7.4))), findsWidgets);

    await tester.tap(find.text('Confirm ride'));
    await tester.pump();

    expect(rides.state.items, hasLength(1));
    expect(rides.state.latest?.toAddress, 'Sector 62, Noida');
    expect(rides.state.latest?.rideType, 'Bike taxi');

    // The sheet's progress bar animates indefinitely, so this pumps the
    // route transition rather than settling.
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('an unconfigured build refuses Google sign-in out loud', (
    tester,
  ) async {
    // Supabase mode with no key compiled in. This used to walk straight into
    // the app with no session, then drop every write in silence; the guard
    // now reports it instead.
    await tester.pumpWidget(const NamasteTripathiApp());
    await tester.pump();

    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Still on onboarding, with a message, rather than through to the shell.
    expect(find.text('Continue with OTP'), findsOneWidget);
    expect(
      find.textContaining('cannot sign you in'),
      findsOneWidget,
      reason: 'a build that cannot authenticate has to say so',
    );
  });
}

class _AcceptingOrders implements OrdersSource {
  @override
  Future<List<FoodOrder>?> fetch() async => null;

  @override
  Future<FoodOrder?> place(FoodOrder order) async => order;
}

class _AcceptingBookings implements BookingsSource {
  @override
  Future<List<Booking>?> fetch() async => null;

  @override
  Future<Booking?> add(Booking booking) async => booking;
}

class _AcceptingRides implements RidesSource {
  @override
  Future<List<Ride>?> fetch() async => null;

  @override
  Future<Ride?> book(Ride ride) async => ride;
}

class _RefusingOrders implements OrdersSource {
  @override
  Future<List<FoodOrder>?> fetch() async => null;

  @override
  Future<FoodOrder?> place(FoodOrder order) async => null;
}
