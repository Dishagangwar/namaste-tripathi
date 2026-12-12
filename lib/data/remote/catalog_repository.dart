import 'package:flutter/foundation.dart';

import '../models.dart';
import '../provider_models.dart';
import '../repositories.dart';
import 'mappers.dart';
import 'supabase_service.dart';

/// Everything the browsing screens need, in one immutable snapshot.
@immutable
class CatalogData {
  const CatalogData({
    required this.restaurants,
    required this.hotels,
    required this.properties,
    required this.providers,
    required this.offers,
    required this.coupons,
    required this.fromRemote,
  });

  /// Nothing loaded yet.
  const CatalogData.empty()
    : restaurants = const [],
      hotels = const [],
      properties = const [],
      providers = const [],
      offers = const [],
      coupons = const [],
      fromRemote = false;

  final List<Restaurant> restaurants;
  final List<Hotel> hotels;
  final List<Property> properties;
  final List<ServicePro> providers;
  final List<Offer> offers;
  final List<Coupon> coupons;

  /// True when these lists came from Supabase.
  final bool fromRemote;
}

/// Reads the public catalogue from Supabase.
///
/// Reads only — the catalogue tables grant `select` to anon and authenticated
/// and nothing else, so content is edited in the dashboard or with a
/// service-role key, never from a phone.
class CatalogRepository implements CatalogSource {
  const CatalogRepository();

  static const _restaurantColumns =
      'id, name, cuisine, rating, delivery_time, cost_for_two, image, tags, '
      'free_delivery, badge, sort_order';

  /// Fetches the whole catalogue. Throws if Supabase cannot be read, so the
  /// app can say so instead of showing stand-in content.
  @override
  Future<CatalogData> fetch() async {
    if (!SupabaseService.isReady) {
      throw StateError('Supabase is not configured.');
    }

    try {
      final client = SupabaseService.client;
      // `order` defaults to DESCENDING in supabase-dart, so `ascending: true`
      // is load-bearing: without it the catalogue renders back to front.
      final results = await Future.wait([
        client
            .from('restaurants')
            .select(_restaurantColumns)
            .order('sort_order', ascending: true),
        client.from('menu_items').select().order('sort_order', ascending: true),
        client.from('hotels').select().order('sort_order', ascending: true),
        client.from('properties').select().order('sort_order', ascending: true),
        client
            .from('service_providers')
            .select()
            .order('sort_order', ascending: true),
        client
            .from('provider_expertise')
            .select()
            .order('sort_order', ascending: true),
        client
            .from('provider_reviews')
            .select()
            .order('sort_order', ascending: true),
        client.from('offers').select().order('sort_order', ascending: true),
        client.from('coupons').select().order('sort_order', ascending: true),
        // Providers who signed up in the app. Optional: without them the
        // rest of the catalogue still loads.
        _optional(
          client
              .from('provider_businesses')
              .select()
              .eq('available', true)
              .neq('business_name', ''),
        ),
        _optional(
          client
              .from('provider_services')
              .select()
              .eq('active', true)
              .order('created_at', ascending: true),
        ),
      ]);

      final restaurantRows = _rows(results[0]);
      final menuRows = _rows(results[1]);
      final hotelRows = _rows(results[2]);
      final propertyRows = _rows(results[3]);
      final providerRows = _rows(results[4]);
      final expertiseRows = _rows(results[5]);
      final reviewRows = _rows(results[6]);
      final offerRows = _rows(results[7]);
      final couponRows = _rows(results[8]);
      final businessRows = _rows(results[9]);
      final serviceRows = _rows(results[10]);

      final menuByRestaurant = <String, List<MenuItem>>{};
      for (final row in menuRows) {
        final parent = str(row, 'restaurant_id');
        if (parent.isEmpty) continue;
        menuByRestaurant
            .putIfAbsent(parent, () => <MenuItem>[])
            .add(menuItemFromRow(row));
      }

      final expertiseByProvider = <String, List<Expertise>>{};
      for (final row in expertiseRows) {
        final parent = str(row, 'provider_id');
        if (parent.isEmpty) continue;
        expertiseByProvider
            .putIfAbsent(parent, () => <Expertise>[])
            .add(expertiseFromRow(row));
      }

      final reviewsByProvider = <String, List<Review>>{};
      for (final row in reviewRows) {
        final parent = str(row, 'provider_id');
        if (parent.isEmpty) continue;
        reviewsByProvider
            .putIfAbsent(parent, () => <Review>[])
            .add(reviewFromRow(row));
      }

      final restaurants = [
        for (final row in restaurantRows)
          restaurantFromRow(
            row,
            menu: menuByRestaurant[str(row, 'id')] ?? const [],
          ),
      ];

      final providers = [
        for (final row in providerRows)
          providerFromRow(
            row,
            expertise: expertiseByProvider[str(row, 'id')] ?? const [],
            testimonials: reviewsByProvider[str(row, 'id')] ?? const [],
          ),
      ];

      final servicesByProvider = <String, List<OfferedService>>{};
      for (final row in serviceRows) {
        final parent = str(row, 'provider_id');
        if (parent.isEmpty) continue;
        servicesByProvider
            .putIfAbsent(parent, () => <OfferedService>[])
            .add(offeredServiceFromRow(row));
      }

      return CatalogData(
        restaurants: restaurants,
        hotels: [for (final row in hotelRows) hotelFromRow(row)],
        properties: [for (final row in propertyRows) propertyFromRow(row)],
        // Real providers first.
        providers: [
          for (final row in businessRows)
            listedProviderFromRow(
              row,
              servicesByProvider[str(row, 'user_id')] ?? const [],
            ),
          ...providers,
        ],
        offers: [for (final row in offerRows) offerFromRow(row)],
        coupons: [for (final row in couponRows) couponFromRow(row)],
        fromRemote: true,
      );
    } catch (error, stack) {
      debugPrint('Supabase: catalogue fetch failed — $error');
      debugPrintStack(stackTrace: stack);
      rethrow;
    }
  }

  Future<dynamic> _optional(Future<dynamic> query) =>
      query.catchError((Object _) => <dynamic>[]);

  List<Map<String, dynamic>> _rows(dynamic result) {
    if (result is! List) return const [];
    return [
      for (final row in result)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }
}
