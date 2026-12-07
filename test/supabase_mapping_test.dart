import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/catalog/catalog_bloc.dart';
import 'package:namaste_tripathi/core/google_auth_config.dart';
import 'package:namaste_tripathi/core/supabase_config.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/icon_registry.dart';
import 'support/mock_data.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/data/provider_models.dart';
import 'package:namaste_tripathi/data/remote/catalog_repository.dart';
import 'package:namaste_tripathi/data/remote/mappers.dart';

/// Rows arrive as untyped JSON, so a renamed or missing column would surface
/// as a runtime crash inside a list builder. These tests pin the mapping and
/// the bundled-data fallback that keeps the app usable offline.
void main() {
  group('row mapping', () {
    test('a restaurant row carries its menu across', () {
      final restaurant = restaurantFromRow(
        {
          'id': 'r1',
          'name': 'The Obsidian Grill',
          'cuisine': 'Wood-fired',
          'rating': 4.9,
          'delivery_time': '25-35 min',
          'cost_for_two': 250,
          'image': 'assets/images/restaurant1.jpg',
          'tags': ['Continental', 'All'],
          'free_delivery': true,
          'badge': 'Crowd Favorite',
        },
        menu: [
          menuItemFromRow({
            'id': 'm1',
            'name': 'Truffle Pasta',
            'price': '225.00',
            'category': 'Popular',
            'is_veg': false,
          }),
        ],
      );

      expect(restaurant.name, 'The Obsidian Grill');
      expect(restaurant.rating, 4.9);
      expect(restaurant.tags, ['Continental', 'All']);
      expect(restaurant.badge, 'Crowd Favorite');
      expect(restaurant.menu.single.price, 225);
      expect(restaurant.menu.single.isVeg, isFalse);
    });

    test('missing columns fall back instead of throwing', () {
      final hotel = hotelFromRow({'id': 'h9'});

      expect(hotel.name, '');
      expect(hotel.rating, 0);
      expect(hotel.gallery, isEmpty);
      expect(hotel.amenities, isEmpty);
      expect(hotel.discountPercent, 0);
    });

    test('an empty badge reads as no badge', () {
      expect(restaurantFromRow({'id': 'r9', 'badge': ''}).badge, isNull);
      expect(restaurantFromRow({'id': 'r9'}).badge, isNull);
    });

    test('hex colours parse in both lengths, bad ones fall back', () {
      expect(colorFromHex('#C2185B'), const Color(0xFFC2185B));
      expect(colorFromHex('0E7490'), const Color(0xFF0E7490));
      expect(colorFromHex('#800B4EA2'), const Color(0x800B4EA2));
      // Asserted against the token, not a literal, so re-theming the app
      // cannot leave this test pinning a colour nothing uses any more.
      expect(colorFromHex('nonsense'), AppColors.primary);
      expect(colorFromHex(null), AppColors.primary);
    });

    test('expertise icons resolve by name and degrade safely', () {
      expect(
        expertiseFromRow({'label': 'Wiring', 'icon': 'electrical_services'})
            .icon,
        Icons.electrical_services_rounded,
      );
      expect(
        expertiseFromRow({'label': 'Something new', 'icon': 'not_a_real_icon'})
            .icon,
        iconFromName(null),
      );
    });

    test('a booking round-trips through the insert payload', () {
      const booking = Booking(
        id: 'local-1',
        title: 'Azure Bay Resort',
        subtitle: 'Ocean Suite',
        kind: 'Luxury Stay',
        when: 'Oct 24 - Oct 28',
        status: BookingStatus.processing,
        image: 'assets/images/hotel4.jpg',
        location: 'Amalfi, Italy',
        reference: '#AB-992384',
      );

      final payload = bookingToRow(booking);
      // id and user_id are the database's to assign.
      expect(payload.containsKey('id'), isFalse);
      expect(payload.containsKey('user_id'), isFalse);
      expect(payload['status'], 'processing');

      final restored = bookingFromRow({...payload, 'id': 'uuid-from-db'});
      expect(restored.id, 'uuid-from-db');
      expect(restored.title, booking.title);
      expect(restored.status, BookingStatus.processing);
      expect(restored.location, 'Amalfi, Italy');
    });

    test('an order row round-trips through the insert payload', () {
      const order = FoodOrder(
        id: 'local',
        restaurantId: 'r1',
        restaurantName: 'The Obsidian Grill',
        image: 'assets/images/restaurant1.jpg',
        lines: [
          OrderLine(itemId: 'm1', name: 'Pasta', quantity: 2, price: 225),
        ],
        subtotal: 450,
        deliveryFee: 50,
        taxes: 41,
        discount: 90,
        total: 451,
        paymentMethod: 'gpay',
        couponCode: 'SAVE20',
        instructions: ['No onion'],
      );

      final row = orderToRow(order);
      // The id and user_id are the database's to fill.
      expect(row.containsKey('id'), isFalse);
      expect(row.containsKey('user_id'), isFalse);

      final parsed = orderFromRow({...row, 'id': 'srv', 'reference': '#NT-1'});
      expect(parsed.id, 'srv');
      expect(parsed.reference, '#NT-1');
      expect(parsed.restaurantName, 'The Obsidian Grill');
      expect(parsed.lines.single.quantity, 2);
      expect(parsed.lines.single.total, 450);
      expect(parsed.couponCode, 'SAVE20');
      expect(parsed.instructions, ['No onion']);
      expect(parsed.total, 451);
    });

    test('on_the_way is mapped explicitly in both directions', () {
      // The enum name is `onTheWay`, so neither direction can be derived
      // from it -- a snake_case assumption would silently fail.
      expect(orderStatusToWire(OrderStatus.onTheWay), 'on_the_way');
      expect(orderFromRow({'status': 'on_the_way'}).status,
          OrderStatus.onTheWay);
      expect(orderFromRow({'status': 'teleporting'}).status,
          OrderStatus.placed);
    });

    test('an order with no lines parses as an empty order, not a crash', () {
      final parsed = orderFromRow({'id': 'o1'});
      expect(parsed.lines, isEmpty);
      expect(parsed.itemCount, 0);
      expect(parsed.total, 0);
    });

    test('a ride row round-trips through the insert payload', () {
      const ride = Ride(
        id: 'local',
        optionId: 'bike',
        rideType: 'Bike taxi',
        fromAddress: 'Home',
        toAddress: 'Sector 62',
        distanceKm: 7.4,
        fare: 74,
        eta: '3 min away',
      );

      final row = rideToRow(ride);
      expect(row.containsKey('id'), isFalse);

      final parsed = rideFromRow({...row, 'id': 'srv', 'reference': '#RD-1'});
      expect(parsed.id, 'srv');
      expect(parsed.optionId, 'bike');
      expect(parsed.distanceKm, 7.4);
      expect(parsed.fare, 74);
      expect(parsed.status, RideStatus.searching);
    });

    test('a ride option row resolves its icon and colour', () {
      final option = rideOptionFromRow({
        'id': 'erickshaw',
        'title': 'E-rickshaw',
        'subtitle': 'Cheaper and Reliable',
        'icon': 'electric_rickshaw',
        'color': '#16A34A',
        'eta': '6 min away',
        'price_per_km': 6,
      });

      expect(option.icon, kIconRegistry['electric_rickshaw']);
      expect(option.color.toARGB32(), 0xFF16A34A);
      // 6 x 10 = 60, plus the flag-down charge.
      expect(option.fareFor(10), 60 + RideOption.baseFare);
    });

    test('the config payload splits the wide tile out of the grid', () {
      final config = appConfigFromRow({
        'categories': [
          {'id': 'food', 'label': 'Food', 'icon': 'restaurant', 'is_wide': false},
          {'id': 'pros', 'label': 'Pros', 'icon': 'handyman', 'is_wide': true},
        ],
        'saved_places': [
          {'id': 'h', 'icon': 'home', 'label': 'Home', 'address': 'A'},
        ],
        'filters': {
          'cuisine': ['All', 'Thali'],
        },
        'traveler_tip': 'Carry water.',
      }, kBundledConfig);

      expect(config.categories.single.id, 'food');
      expect(config.wideCategory.id, 'pros');
      expect(config.savedPlaces.single.label, 'Home');
      expect(config.filtersFor('cuisine'), ['All', 'Thali']);
      expect(config.travelerTip, 'Carry water.');
      // Not served, so the bundled classes stand.
      expect(config.rideOptions, kBundledConfig.rideOptions);
    });

    test('an empty config payload falls back field by field', () {
      final config = appConfigFromRow(const {}, kBundledConfig);

      expect(config.categories, kBundledConfig.categories);
      expect(config.wideCategory, kBundledConfig.wideCategory);
      expect(config.savedPlaces, kBundledConfig.savedPlaces);
      expect(config.rideOptions, kBundledConfig.rideOptions);
      expect(config.travelerTip, kBundledConfig.travelerTip);
      expect(config.filtersFor(FilterGroup.provider),
          kProviderFilters);
    });

    test('an empty filter group is dropped rather than served empty', () {
      // An empty chip row would look broken; the bundled group stands.
      final config = appConfigFromRow({
        'filters': {'cuisine': <String>[]},
      }, kBundledConfig);

      expect(config.filtersFor(FilterGroup.cuisine), kCuisineFilters);
    });

    test('an unknown booking status does not crash the list', () {
      expect(
        bookingFromRow({'id': 'b1', 'status': 'cancelled'}).status,
        BookingStatus.confirmed,
      );
    });
  });

  group('config', () {
    test('the project URL is baked in', () {
      expect(SupabaseConfig.url, 'https://cwfozayeingrqomplcgg.supabase.co');
    });

    test('a build with no key is not treated as configured', () {
      // Nothing passes --dart-define to `flutter test`, so this is the
      // offline path every other test relies on.
      expect(SupabaseConfig.key, isEmpty);
      expect(SupabaseConfig.isConfigured, isFalse);
    });
  });

  group('Google client IDs', () {
    test('a real client ID is accepted', () {
      expect(
        GoogleAuthConfig.looksLikeClientId(
          '229993461987-rj1oj8h8envnjpdbhrjpnosnuc7f3dgj'
          '.apps.googleusercontent.com',
        ),
        isTrue,
      );
    });

    test('a placeholder ending in the real suffix is refused', () {
      // This one got through a suffix-only check and reported the build as
      // configured, so sign-in failed inside Google's SDK instead of here.
      expect(
        GoogleAuthConfig.looksLikeClientId(
          'PASTE_YOUR_IOS_CLIENT_ID.apps.googleusercontent.com',
        ),
        isFalse,
      );
    });

    test('a stray character before the project number is refused', () {
      // Left behind by overwriting PASTE_YOUR_WEB_CLIENT_ID: the P stayed.
      expect(
        GoogleAuthConfig.looksLikeClientId(
          'P229993461987-rj1oj8h8envnjpdbhrjpnosnuc7f3dgj'
          '.apps.googleusercontent.com',
        ),
        isFalse,
      );
    });

    test('empty and almost-right values are refused', () {
      expect(GoogleAuthConfig.looksLikeClientId(''), isFalse);
      expect(GoogleAuthConfig.looksLikeClientId('229993461987'), isFalse);
      expect(
        GoogleAuthConfig.looksLikeClientId('229993461987-abc.googleusercontent.com'),
        isFalse,
      );
      // Trailing text after the suffix must not slip past either.
      expect(
        GoogleAuthConfig.looksLikeClientId(
          '229993461987-abc.apps.googleusercontent.com/extra',
        ),
        isFalse,
      );
    });

    test('a build with no client ID is not treated as configured', () {
      // Nothing is compiled in under `flutter test`.
      expect(GoogleAuthConfig.isConfigured, isFalse);
      expect(GoogleAuthConfig.serverClientIdOrNull, isNull);
      expect(GoogleAuthConfig.iosClientIdOrNull, isNull);
    });
  });

  group('without Supabase', () {
    test('the catalogue read fails instead of inventing content', () async {
      await expectLater(const CatalogRepository().fetch(), throwsStateError);
    });

    test('the bloc opens empty and reports a failed load', () async {
      final bloc = CatalogBloc(repository: const CatalogRepository());
      expect(bloc.state.restaurants, isEmpty);

      bloc.add(const CatalogRequested());
      await bloc.stream.firstWhere((s) => s.status == CatalogStatus.failed);
      expect(bloc.state.isLive, isFalse);
      expect(bloc.state.restaurants, isEmpty);
      await bloc.close();
    });
  });

  test('an order sends its reference to the database', () {
    const order = FoodOrder(
      id: 'local-1',
      restaurantId: 'r1',
      restaurantName: 'x',
      image: '',
      lines: [],
      subtotal: 0,
      deliveryFee: 0,
      taxes: 0,
      discount: 0,
      total: 0,
      paymentMethod: 'gpay',
      reference: '#FD-123',
    );
    expect(orderToRow(order)['reference'], '#FD-123');
  });

  group('provider workspace rows', () {
    test('every job status survives the wire and back', () {
      for (final status in JobStatus.values) {
        expect(jobStatusFromWire(jobStatusToWire(status)), status);
      }
      expect(jobStatusToWire(JobStatus.inProgress), 'in_progress');
      expect(jobStatusFromWire('nonsense'), JobStatus.requested);
    });

    test('a job row parses, including a completed time', () {
      final job = jobFromRow({
        'id': 'abc',
        'customer_name': 'Aarav',
        'service': 'Leak repair',
        'scheduled_for': '2026-12-02T10:30:00Z',
        'address': 'B-14',
        'amount': '450.00',
        'status': 'completed',
        'completed_at': '2026-12-02T12:00:00Z',
      });
      expect(job.customer, 'Aarav');
      expect(job.amount, 450);
      expect(job.status, JobStatus.completed);
      expect(job.completedAt, isNotNull);
    });

    test('a service and a business round-trip through their payloads', () {
      const service = OfferedService(
        id: 'x',
        name: 'Fan fitting',
        price: 300,
        minutes: 45,
        active: false,
      );
      expect(offeredServiceToRow(service), {
        'name': 'Fan fitting',
        'price': 300.0,
        'minutes': 45,
        'active': false,
      });
      final back = offeredServiceFromRow({'id': 'x', ...offeredServiceToRow(service)});
      expect(back.active, isFalse);
      expect(back.minutes, 45);

      const business = BusinessProfile(
        businessName: 'Co',
        category: 'Cleaning',
        about: 'a',
        area: 'b',
      );
      final row = businessToRow(business, false);
      expect(row['available'], isFalse);
      expect(businessFromRow(row).businessName, 'Co');
    });
  });
}
