part of 'bookings_bloc.dart';

enum BookingsStatus { initial, loading, ready }

final class BookingsState extends Equatable {
  const BookingsState({
    this.items = const [],
    this.status = BookingsStatus.initial,
  });

  final List<Booking> items;
  final BookingsStatus status;

  bool get isLoading => status == BookingsStatus.loading;

  BookingsState copyWith({List<Booking>? items, BookingsStatus? status}) =>
      BookingsState(items: items ?? this.items, status: status ?? this.status);

  @override
  List<Object?> get props => [items, status];
}
