import 'package:flutter/foundation.dart';

import '../places.dart';
import '../repositories.dart';
import 'supabase_service.dart';

/// Calls the `places-search` Edge Function, which holds the Google key.
class PlacesRepository implements PlacesSource {
  const PlacesRepository();

  @override
  Future<List<NearbyRestaurant>?> search({
    String query = '',
    GeoPoint? near,
  }) async {
    if (!SupabaseService.isReady || !SupabaseService.isSignedIn) return null;
    try {
      final response = await SupabaseService.client.functions.invoke(
        'places-search',
        body: {
          if (query.isNotEmpty) 'query': query,
          if (near != null) ...{
            'latitude': near.latitude,
            'longitude': near.longitude,
          },
        },
      );
      return [
        for (final p in (response.data as Map)['places'] as List)
          NearbyRestaurant.fromJson(Map<String, dynamic>.from(p as Map)),
      ];
    } catch (error) {
      debugPrint('Supabase: places search failed — $error');
      return null;
    }
  }
}
