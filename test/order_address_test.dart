import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/bookings/bookings_bloc.dart';
import 'package:namaste_tripathi/bloc/cart/cart_bloc.dart';
import 'package:namaste_tripathi/bloc/orders/orders_bloc.dart';
import 'package:namaste_tripathi/bloc/session/session_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/payments.dart';
import 'package:namaste_tripathi/features/food/payment_screen.dart';

import 'support/mock_data.dart';

void main() {
  testWidgets('no order is placed without a chosen address', (tester) async {
    final restaurant = kRestaurants.first;
    final cart = CartBloc()
      ..add(CartItemAdded(restaurant.menu.first, restaurant));
    final orders = OrdersBloc();
    await cart.stream.first;

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cart),
          BlocProvider.value(value: orders),
          BlocProvider(create: (_) => BookingsBloc()),
          // The address is still the placeholder.
          BlocProvider(create: (_) => SessionBloc()),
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
    await tester.pump();

    expect(find.textContaining('Choose a delivery address'), findsOneWidget);
    expect(orders.state.items, isEmpty);
    expect(cart.state.isEmpty, isFalse);
  });
}
