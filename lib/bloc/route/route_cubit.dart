import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/places.dart';
import '../../data/repositories.dart';
import '../../data/route_estimate.dart';

enum RouteStatus {
  idle,
  loading,
  ready,
  needsLocation,
  notFound,
  tooFar,
  failed,
}

class RouteState extends Equatable {
  const RouteState({this.status = RouteStatus.idle, this.estimate});

  final RouteStatus status;

  /// Set only when [status] is ready.
  final RouteEstimate? estimate;

  @override
  List<Object?> get props => [status, estimate];
}

/// The distance a ride would cover, which is what its fare is based on.
class RouteCubit extends Cubit<RouteState> {
  RouteCubit({required this.source}) : super(const RouteState());

  /// The database refuses longer rides.
  static const maxKm = 100;

  final RoutesSource source;

  int _latest = 0;

  /// The destination changed, so any estimate no longer applies.
  void reset() {
    _latest++;
    emit(const RouteState());
  }

  Future<void> request(
    String destination,
    Future<GeoPoint?> Function() locate,
  ) async {
    final request = ++_latest;
    bool stale() => isClosed || request != _latest;
    void show(RouteStatus status, [RouteEstimate? estimate]) =>
        emit(RouteState(status: status, estimate: estimate));

    show(RouteStatus.loading);
    final origin = await locate();
    if (stale()) return;
    if (origin == null) return show(RouteStatus.needsLocation);

    final result = await source.estimate(
      origin: origin,
      destination: destination,
    );
    if (stale()) return;

    final estimate = result.estimate;
    if (estimate == null) {
      show(result.notFound ? RouteStatus.notFound : RouteStatus.failed);
    } else if (estimate.distanceKm > maxKm) {
      show(RouteStatus.tooFar);
    } else {
      show(RouteStatus.ready, estimate);
    }
  }
}
