import 'package:flutter/foundation.dart';

import 'remote/auth_repository.dart';
import 'remote/bookings_repository.dart';
import 'remote/catalog_repository.dart';
import 'remote/config_repository.dart';
import 'remote/favourites_repository.dart';
import 'remote/listings_repository.dart';
import 'remote/orders_repository.dart';
import 'remote/places_repository.dart';
import 'remote/provider_repository.dart';
import 'remote/rides_repository.dart';
import 'remote/routes_repository.dart';
import 'remote/service_requests_repository.dart';
import 'repositories.dart';

/// Where the app's data comes from. There is one answer -- Supabase -- and
/// this interface exists only so tests can stand in a fake.
class BackendSources {
  const BackendSources();

  CatalogSource catalog() => const CatalogRepository();
  BookingsSource bookings() => const BookingsRepository();
  FavouritesSource favourites() => const FavouritesRepository();
  AuthSource auth() => const AuthRepository();
  ConfigSource config() => const ConfigRepository();
  OrdersSource orders() => const OrdersRepository();
  RidesSource rides() => const RidesRepository();
  PlacesSource places() => const PlacesRepository();
  ListingsSource listings() => const ListingsRepository();
  RoutesSource routes() => const RoutesRepository();
  ServiceRequestsSource serviceRequests() => const ServiceRequestsRepository();
  ProviderSource? provider() => const ProviderRepository();
}

class Backend {
  const Backend._();

  static BackendSources _sources = const BackendSources();

  @visibleForTesting
  static set sources(BackendSources value) => _sources = value;

  @visibleForTesting
  static void reset() => _sources = const BackendSources();

  static CatalogSource catalog() => _sources.catalog();
  static BookingsSource bookings() => _sources.bookings();
  static FavouritesSource favourites() => _sources.favourites();
  static AuthSource auth() => _sources.auth();
  static ConfigSource config() => _sources.config();
  static OrdersSource orders() => _sources.orders();
  static RidesSource rides() => _sources.rides();
  static PlacesSource places() => _sources.places();
  static ListingsSource listings() => _sources.listings();
  static RoutesSource routes() => _sources.routes();
  static ServiceRequestsSource serviceRequests() => _sources.serviceRequests();
  static ProviderSource? provider() => _sources.provider();
}
