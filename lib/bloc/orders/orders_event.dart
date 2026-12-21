part of 'orders_bloc.dart';

sealed class OrdersEvent extends Equatable {
  const OrdersEvent();

  @override
  List<Object?> get props => const [];
}

/// Load the signed-in user's order history.
final class OrdersRequested extends OrdersEvent {
  const OrdersRequested();
}

final class OrderPlaced extends OrdersEvent {
  const OrderPlaced(this.order, {this.result});
  final FoodOrder order;

  /// Completed with the stored order, or null if it was not accepted, for a
  /// sender that has to know before it carries on.
  final Completer<FoodOrder?>? result;

  @override
  List<Object?> get props => [order.id];
}

/// Forget everything loaded for the account that is signing out.
final class OrdersCleared extends OrdersEvent {
  const OrdersCleared();
}
