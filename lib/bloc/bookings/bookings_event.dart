part of 'bookings_bloc.dart';

sealed class BookingsEvent extends Equatable {
  const BookingsEvent();

  @override
  List<Object?> get props => const [];
}

/// Load the signed-in user's bookings, replacing the sample itinerary.
final class BookingsRequested extends BookingsEvent {
  const BookingsRequested();
}

final class BookingAdded extends BookingsEvent {
  const BookingAdded(this.booking, {this.result});
  final Booking booking;

  /// Completed with whether it was stored, for a screen that has to know
  /// before it says the booking is confirmed.
  final Completer<bool>? result;

  @override
  List<Object?> get props => [booking.id];
}

/// Forget everything loaded for the account that is signing out.
final class BookingsCleared extends BookingsEvent {
  const BookingsCleared();
}
