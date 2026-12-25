import 'listings.dart';
import 'models.dart';
import 'places.dart';
import 'provider_models.dart';
import 'route_estimate.dart';
import 'service_requests.dart';
import 'remote/catalog_repository.dart' show CatalogData;

export 'remote/catalog_repository.dart' show CatalogData;

/// What the blocs depend on. The app implements these in `remote/`; tests
/// stand in fakes.

abstract interface class CatalogSource {
  Future<CatalogData> fetch();
}

abstract interface class BookingsSource {
  /// Null means there was nothing to read from -- keep what is on screen.
  Future<List<Booking>?> fetch();
  Future<Booking?> add(Booking booking);
}

abstract interface class FavouritesSource {
  static const propertyType = 'property';
  static const restaurantType = 'restaurant';

  Future<Map<String, Set<String>>?> fetch();
  Future<void> add(String itemType, String itemId);
  Future<void> remove(String itemType, String itemId);
}

/// How a provider sign-in ended.
///
/// Cancelling is deliberately not a failure. The user tapped the Google
/// button, saw the account sheet and backed out; showing them an error for
/// changing their mind would be wrong, so the UI needs to tell the two apart.
enum SignInOutcome { signedIn, cancelled, failed }

class SignInResult {
  const SignInResult(this.outcome, {this.message});

  final SignInOutcome outcome;

  /// Set only when [outcome] is [SignInOutcome.failed].
  final String? message;

  static const signedIn = SignInResult(SignInOutcome.signedIn);
  static const cancelled = SignInResult(SignInOutcome.cancelled);

  factory SignInResult.failed(String message) =>
      SignInResult(SignInOutcome.failed, message: message);

  bool get isSignedIn => outcome == SignInOutcome.signedIn;
  bool get isCancelled => outcome == SignInOutcome.cancelled;
}

abstract interface class AuthSource {
  bool get isSignedIn;

  String formatPhone(String countryCode, String number);

  /// Signs in with Google, through the native account picker.
  Future<SignInResult> signInWithGoogle();

  /// Null on success, or a message to show the user.
  Future<String?> sendOtp({required String countryCode, required String phone});

  Future<String?> verifyOtp({
    required String countryCode,
    required String phone,
    required String token,
  });

  Future<Map<String, dynamic>?> fetchProfile();

  Future<void> saveProfile({
    String? fullName,
    String? role,
    String? locationLabel,
    String? address,
  });

  Future<void> signOut();
}

/// The service tiles, filter chips, saved addresses, ride classes and
/// editorial copy. Null means fall back to the bundled taxonomy.
abstract interface class ConfigSource {
  Future<AppConfig?> fetch();
}

abstract interface class OrdersSource {
  /// Null means there was nothing to read from -- keep what is on screen.
  Future<List<FoodOrder>?> fetch();

  /// Returns the stored order, carrying the id and reference the server
  /// assigned, or null when it could not be saved.
  Future<FoodOrder?> place(FoodOrder order);
}

abstract interface class RidesSource {
  Future<List<Ride>?> fetch();
  Future<Ride?> book(Ride ride);
}

/// Everything the service-provider workspace shows, as one read.
class ProviderWorkspace {
  const ProviderWorkspace({
    required this.business,
    required this.available,
    required this.services,
    required this.jobs,
  });

  final BusinessProfile business;
  final bool available;
  final List<OfferedService> services;
  final List<JobRequest> jobs;
}

/// The signed-in provider's business, services and jobs.
///
/// The cubit shows a change straight away and then writes it. Each write
/// answers whether it was stored, so a refused one can be taken back; a
/// failure is logged by the implementation rather than thrown into the UI.
abstract interface class ProviderSource {
  /// Null means there was nothing to read from -- keep what is on screen.
  Future<ProviderWorkspace?> fetch();

  Future<bool> saveBusiness(
    BusinessProfile business, {
    required bool available,
  });

  /// Returns the stored service, carrying its database id, or null.
  Future<OfferedService?> addService(OfferedService service);
  Future<bool> updateService(OfferedService service);
  Future<bool> removeService(String id);

  Future<bool> setJobStatus(
    String id,
    JobStatus status, {
    DateTime? completedAt,
  });
}

/// Real restaurants or hotels near a point or matching a term.
abstract interface class PlacesSource {
  /// Null means the search could not be made.
  Future<List<NearbyPlace>?> search({
    PlaceKind kind,
    String query,
    GeoPoint? near,
  });
}

/// Properties posted by their owners.
abstract interface class ListingsSource {
  /// The signed-in user, or null.
  String? get userId;

  /// Null on success, otherwise what to tell the user.
  Future<String?> publish(ListingDraft draft);

  Future<bool> remove(Property property);

  /// The owner's number. Only signed-in users get one.
  Future<String?> phoneFor(String propertyId);
}

/// Road distance from a point to a typed destination.
abstract interface class RoutesSource {
  Future<RouteResult> estimate({
    required GeoPoint origin,
    required String destination,
  });
}

/// Requests a customer sends to listed providers.
abstract interface class ServiceRequestsSource {
  /// The signed-in user, or null.
  String? get userId;

  /// Null on success, otherwise what to tell the user.
  Future<String?> create({
    required String providerId,
    required String service,
    required DateTime when,
    required String address,
    required String notes,
  });

  /// Newest first, or null if they could not be read.
  Future<List<ServiceRequest>?> mine();
}
