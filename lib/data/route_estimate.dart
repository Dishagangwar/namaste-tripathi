/// The road distance and riding time between two places.
class RouteEstimate {
  const RouteEstimate({required this.distanceKm, required this.minutes});

  final double distanceKm;
  final int minutes;
}

/// Either an [estimate], or nothing with [notFound] saying why: true if there
/// is no route to that destination, false if the request itself failed.
typedef RouteResult = ({RouteEstimate? estimate, bool notFound});
