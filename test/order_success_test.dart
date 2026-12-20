import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/orders/orders_bloc.dart';
import 'package:namaste_tripathi/bloc/session/session_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/features/food/order_success_screen.dart';

void main() {
  testWidgets('a cash order is shown as still to be paid', (tester) async {
    const order = FoodOrder(
      id: 'o1',
      restaurantId: 'r1',
      restaurantName: 'Spice Garden',
      image: 'assets/images/missing.jpg',
      lines: [],
      subtotal: 100,
      deliveryFee: 50,
      taxes: 9,
      discount: 0,
      total: 159,
      paymentMethod: 'cod',
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => OrdersBloc()),
          BlocProvider(create: (_) => SessionBloc()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const OrderSuccessScreen(order: order),
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('To pay on delivery'), 200);

    expect(find.text('Total Paid'), findsNothing);
  });
}
