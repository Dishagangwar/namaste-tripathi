import 'package:flutter/foundation.dart';

import '../places.dart';
import '../repositories.dart';
import '../route_estimate.dart';
import 'supabase_service.dart';

/// Calls the `route-estimate` Edge Function, which holds the Google key.
class RoutesRepository implements RoutesSource {
  const RoutesRepository();

  @override
  Future<RouteResult> estimate({
    required GeoPoint origin,
    required String destination,
  }) async {
    const failed = (estimate: null, notFound: false);
    if (!SupabaseService.isReady || !SupabaseService.isSignedIn) return failed;
    try {
      final response = await SupabaseService.client.functions.invoke(
        'route-estimate',
        body: {
          'latitude': origin.latitude,
          'longitude': origin.longitude,
          'destination': destination,
        },
      );
      final route = (response.data as Map)['route'] as Map?;
      if (route == null) return (estimate: null, notFound: true);
      return (
        estimate: RouteEstimate(
          distanceKm: (route['distanceKm'] as num).toDouble(),
          minutes: (route['minutes'] as num).toInt(),
        ),
        notFound: false,
      );
    } catch (error) {
      debugPrint('Supabase: route estimate failed — $error');
      return failed;
    }
  }
}
