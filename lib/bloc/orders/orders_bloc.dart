import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../data/backend.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

part 'orders_event.dart';
part 'orders_state.dart';

/// Food orders the user has placed.
///
/// Placing one adds it to the list with its local id at once, then replaces it
/// with the stored row, which carries the id and the reference number the
/// server assigned, or removes it if the server did not accept it.
class OrdersBloc extends Bloc<OrdersEvent, OrdersState> {
  OrdersBloc({OrdersSource? repository})
    : repository = repository ?? Backend.orders(),
      super(const OrdersState()) {
    on<OrdersCleared>((_, emit) => emit(const OrdersState()));
    on<OrdersRequested>(_onRequested);
    on<OrderPlaced>(_onPlaced);
  }

  final OrdersSource repository;

  Future<void> _onRequested(
    OrdersRequested event,
    Emitter<OrdersState> emit,
  ) async {
    if (state.isLoading) return;
    emit(state.copyWith(status: OrdersStatus.loading));
    final remote = await repository.fetch();
    emit(
      state.copyWith(items: remote ?? state.items, status: OrdersStatus.ready),
    );
  }

  Future<void> _onPlaced(OrderPlaced event, Emitter<OrdersState> emit) async {
    emit(
      state.copyWith(
        items: [event.order, ...state.items],
        status: OrdersStatus.placing,
      ),
    );

    final stored = await repository.place(event.order);
    event.result?.complete(stored);

    final items = [...state.items];
    final index = items.indexWhere((o) => o.id == event.order.id);
    // A refused order is taken off the list: it does not exist, and the sender
    // has kept the basket so it can be placed again.
    if (index != -1) {
      stored == null ? items.removeAt(index) : items[index] = stored;
    }

    emit(
      state.copyWith(
        items: items,
        status: stored == null ? OrdersStatus.failed : OrdersStatus.ready,
      ),
    );
  }
}
