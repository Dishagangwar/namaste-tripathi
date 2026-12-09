import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/places.dart';
import '../../data/repositories.dart';

enum NearbyStatus { loading, ready, needsLocation, failed }

class NearbyState extends Equatable {
  const NearbyState({
    this.status = NearbyStatus.loading,
    this.places = const [],
    this.origin,
  });

  final NearbyStatus status;
  final List<NearbyPlace> places;

  /// Where the search was centred, for showing distances.
  final GeoPoint? origin;

  @override
  List<Object?> get props => [status, places, origin];
}

/// Real places (restaurants or hotels) around the user, or matching what they typed.
class NearbyCubit extends Cubit<NearbyState> {
  NearbyCubit({
    required this.source,
    required this.locate,
    this.kind = PlaceKind.restaurant,
  }) : super(const NearbyState());

  final PlacesSource source;
  final PlaceKind kind;
  final Future<GeoPoint?> Function() locate;

  int _latest = 0;

  Future<void> search([String query = '']) async {
    final request = ++_latest;
    // A slow answer must not overwrite a newer one.
    bool stale() => isClosed || request != _latest;

    emit(const NearbyState());
    final origin = await locate();
    if (stale()) return;

    // A typed search works without a location; "near me" cannot.
    if (origin == null && query.isEmpty) {
      emit(const NearbyState(status: NearbyStatus.needsLocation));
      return;
    }

    final places = await source.search(kind: kind, query: query, near: origin);
    if (stale()) return;
    emit(
      places == null
          ? const NearbyState(status: NearbyStatus.failed)
          : NearbyState(
              status: NearbyStatus.ready,
              places: places,
              origin: origin,
            ),
    );
  }
}
