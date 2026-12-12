import 'package:namaste_tripathi/data/backend.dart';
import 'package:namaste_tripathi/data/listings.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/data/places.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/data/route_estimate.dart';
import 'package:namaste_tripathi/data/service_requests.dart';

import 'api/api_client.dart';
import 'api/api_repositories.dart';

/// Fake sources for tests: dio talking to the in-process demo server.
class DemoSources extends BackendSources {
  DemoSources([ApiClient? client]) : client = client ?? ApiClient.demo();

  final ApiClient client;

  @override
  CatalogSource catalog() => ApiCatalogRepository(client);
  @override
  BookingsSource bookings() => ApiBookingsRepository(client);
  @override
  FavouritesSource favourites() => ApiFavouritesRepository(client);
  @override
  AuthSource auth() => ApiAuthRepository(client);
  @override
  ConfigSource config() => ApiConfigRepository(client);
  @override
  OrdersSource orders() => ApiOrdersRepository(client);
  @override
  RidesSource rides() => ApiRidesRepository(client);
  @override
  ProviderSource? provider() => null;
  @override
  PlacesSource places() => const _NoPlaces();
  @override
  ListingsSource listings() => const _NoListings();
  @override
  RoutesSource routes() => const _FixedRoute();
  @override
  ServiceRequestsSource serviceRequests() => const _NoRequests();
}

class _NoPlaces implements PlacesSource {
  const _NoPlaces();

  @override
  Future<List<NearbyPlace>?> search({
    PlaceKind kind = PlaceKind.restaurant,
    String query = '',
    GeoPoint? near,
  }) async => const [];
}

class _NoListings implements ListingsSource {
  const _NoListings();

  @override
  String? get userId => null;
  @override
  Future<String?> publish(ListingDraft draft) async => 'Not available.';
  @override
  Future<bool> remove(Property property) async => false;
  @override
  Future<String?> phoneFor(String propertyId) async => null;
}

/// Every destination is the same short trip.
class _FixedRoute implements RoutesSource {
  const _FixedRoute();

  @override
  Future<RouteResult> estimate({
    required GeoPoint origin,
    required String destination,
  }) async => (
    estimate: const RouteEstimate(distanceKm: 7.4, minutes: 18),
    notFound: false,
  );
}

class _NoRequests implements ServiceRequestsSource {
  const _NoRequests();

  @override
  String? get userId => null;
  @override
  Future<String?> create({
    required String providerId,
    required String service,
    required DateTime when,
    required String address,
    required String notes,
  }) async => 'Not available.';
  @override
  Future<List<ServiceRequest>?> mine() async => const [];
}
