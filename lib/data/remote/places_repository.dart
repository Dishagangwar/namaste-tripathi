import 'package:flutter/foundation.dart';

import '../places.dart';
import '../repositories.dart';
import 'supabase_service.dart';

/// Calls the `places-search` Edge Function, which holds the Google key.
class PlacesRepository implements PlacesSource {
  const PlacesRepository();

  @override
  Future<List<NearbyPlace>?> search({
    PlaceKind kind = PlaceKind.restaurant,
    String query = '',
    GeoPoint? near,
  }) async {
    if (!SupabaseService.isReady || !SupabaseService.isSignedIn) return null;
    try {
      final response = await SupabaseService.client.functions.invoke(
        'places-search',
        body: {
          'kind': kind.apiType,
          if (query.isNotEmpty) 'query': query,
          if (near != null) ...{
            'latitude': near.latitude,
            'longitude': near.longitude,
          },
        },
      );
      return [
        for (final p in (response.data as Map)['places'] as List)
          NearbyPlace.fromJson(Map<String, dynamic>.from(p as Map)),
      ];
    } catch (error) {
      debugPrint('Supabase: places search failed — $error');
      return null;
    }
  }
}
