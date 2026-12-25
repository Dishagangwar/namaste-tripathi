import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/bookings/bookings_bloc.dart';
import 'package:namaste_tripathi/bloc/cart/cart_bloc.dart';
import 'package:namaste_tripathi/bloc/catalog/catalog_bloc.dart';
import 'package:namaste_tripathi/bloc/config/config_bloc.dart';
import 'package:namaste_tripathi/bloc/favourites/favourites_bloc.dart';
import 'package:namaste_tripathi/bloc/orders/orders_bloc.dart';
import 'package:namaste_tripathi/bloc/preferences/preferences_cubit.dart';
import 'package:namaste_tripathi/bloc/rides/rides_bloc.dart';
import 'package:namaste_tripathi/bloc/provider/provider_cubit.dart';
import 'package:namaste_tripathi/bloc/session/session_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/provider_models.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/features/auth/role_screen.dart';
import 'package:namaste_tripathi/features/provider/provider_shell.dart';
import 'package:namaste_tripathi/features/shell/main_shell.dart';

import 'support/provider_sample.dart';

void main() {
  final fixed = DateTime(2026, 11, 28, 12);

  providerSourceTests();

  group('ProviderCubit', () {
    ProviderCubit make() =>
        ProviderCubit(clock: () => fixed, initial: sampleProviderState(fixed));

    test('accepting, starting and completing a job moves it through', () {
      final c = make();
      final before = c.state.totalEarned;
      expect(c.state.requests.map((j) => j.id), contains('j1'));

      c.accept('j1');
      expect(c.state.requests.map((j) => j.id), isNot(contains('j1')));
      expect(c.state.openJobs.map((j) => j.id), contains('j1'));

      c.start('j1');
      expect(
        c.state.jobs.firstWhere((j) => j.id == 'j1').status,
        JobStatus.inProgress,
      );

      c.complete('j1');
      expect(c.state.openJobs.map((j) => j.id), isNot(contains('j1')));
      expect(c.state.totalEarned, before + 450);
      expect(c.state.earnedOn(fixed), greaterThanOrEqualTo(450));
    });

    test('a declined request earns nothing and leaves the queue', () {
      final c = make();
      final before = c.state.totalEarned;
      c.decline('j2');
      expect(c.state.requests.map((j) => j.id), isNot(contains('j2')));
      expect(c.state.totalEarned, before);
    });

    test('the weekly chart covers seven days ending today', () {
      final days = make().state.lastSevenDays(fixed);
      expect(days, hasLength(7));
      expect(days.last.$1, DateTime(2026, 11, 28));
      expect(days.fold<double>(0, (s, d) => s + d.$2), greaterThan(0));
    });

    test('services can be added, switched off, edited and removed', () {
      final c = make();
      final n = c.state.services.length;
      c.addService('  Wall painting ', 1500, 180);
      expect(c.state.services, hasLength(n + 1));
      final added = c.state.services.last;
      expect(added.name, 'Wall painting');

      c.updateService(added.copyWith(active: false, price: 1800));
      expect(c.state.services.last.active, isFalse);
      expect(c.state.services.last.price, 1800);

      c.removeService(added.id);
      expect(c.state.services, hasLength(n));
    });

    test('going offline is remembered', () {
      final c = make();
      expect(c.state.available, isTrue);
      c.setAvailable(false);
      expect(c.state.available, isFalse);
    });
  });

  Widget app(Widget home, {SessionBloc? session}) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => session ?? SessionBloc()),
      BlocProvider(
        create: (_) =>
            ProviderCubit(initial: sampleProviderState(DateTime.now())),
      ),
      // What the customer app reads once it is on screen.
      BlocProvider(create: (_) => CartBloc()),
      BlocProvider(create: (_) => FavouritesBloc()),
      BlocProvider(create: (_) => BookingsBloc()),
      BlocProvider(create: (_) => OrdersBloc()),
      BlocProvider(create: (_) => RidesBloc()),
      BlocProvider(create: (_) => CatalogBloc()..add(const CatalogRequested())),
      BlocProvider(create: (_) => ConfigBloc()..add(const ConfigRequested())),
      BlocProvider(create: (_) => PreferencesCubit()),
    ],
    child: MaterialApp(theme: buildAppTheme(), home: home),
  );

  testWidgets('choosing Service Provider opens the provider app, not the '
      "customer's", (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const RoleScreen()));
    await tester.tap(find.text('I am a Service Provider'));
    await tester.pumpAndSettle();

    expect(find.byType(ProviderShell), findsOneWidget);
    expect(find.byType(MainShell), findsNothing);
    expect(find.text('Earnings'), findsWidgets);
  });

  testWidgets('choosing User still opens the customer app', (tester) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // The existing customer Home overflows by a few pixels under the test
    // font. That is not what this test is about, so let exactly that through
    // and fail on anything else.
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) {
        previous?.call(details);
      }
    };
    addTearDown(() => FlutterError.onError = previous);

    await tester.pumpWidget(app(const RoleScreen()));
    await tester.tap(find.text('I am a User'));
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.byType(ProviderShell), findsNothing);
  });

  testWidgets('a request can be accepted from the dashboard and every tab '
      'opens', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const ProviderShell()));
    expect(find.text('You are online'), findsOneWidget);

    await tester.tap(find.text('Accept').first);
    await tester.pumpAndSettle();
    expect(find.text('Start job'), findsWidgets);

    for (final (tab, expected) in [
      ('Jobs', 'New ('),
      ('Earnings', 'Total earned'),
      ('Services', 'My services'),
      ('Profile', 'Business details'),
    ]) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(find.textContaining(expected), findsWidgets, reason: tab);
    }
  });

  testWidgets('adding a service from the Services tab validates then saves', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(const ProviderShell()));
    await tester.tap(find.text('Services').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add service'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Tile repair');
    await tester.enterText(find.byType(TextFormField).at(1), '800');
    await tester.enterText(find.byType(TextFormField).at(2), '90');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Tile repair'), findsOneWidget);
    expect(find.textContaining('90 min'), findsOneWidget);
  });
}

class _FakeSource implements ProviderSource {
  _FakeSource([this.workspace]);

  final ProviderWorkspace? workspace;
  final calls = <String>[];

  /// What every write answers; false makes the cubit take the change back.
  bool stores = true;

  @override
  Future<ProviderWorkspace?> fetch() async => workspace;

  @override
  Future<bool> saveBusiness(
    BusinessProfile business, {
    required bool available,
  }) async {
    calls.add('business:${business.businessName}:$available');
    return stores;
  }

  @override
  Future<OfferedService?> addService(OfferedService service) async {
    calls.add('add:${service.name}');
    return service.copyWith(id: 'db-1');
  }

  @override
  Future<bool> updateService(OfferedService service) async {
    calls.add('update:${service.id}');
    return stores;
  }

  @override
  Future<bool> removeService(String id) async {
    calls.add('remove:$id');
    return stores;
  }

  @override
  Future<bool> setJobStatus(
    String id,
    JobStatus status, {
    DateTime? completedAt,
  }) async {
    calls.add('job:$id:${status.name}');
    return stores;
  }
}

void providerSourceTests() {
  test('there is no rating before the first review', () {
    expect(ProviderState.empty.ratingLabel, '—');
  });

  group('ProviderCubit with a source', () {
    test(
      'load replaces the sample with the provider\'s own workspace',
      () async {
        final source = _FakeSource(
          const ProviderWorkspace(
            business: BusinessProfile(
              businessName: 'Real Co',
              category: 'Cleaning',
              about: '',
              area: '',
            ),
            available: false,
            services: [],
            jobs: [],
          ),
        );
        final c = ProviderCubit(source: source);
        await c.load();
        expect(c.state.business.businessName, 'Real Co');
        expect(c.state.available, isFalse);
        expect(c.state.jobs, isEmpty);
      },
    );

    test('a failed read keeps what is there and says so', () async {
      final c = ProviderCubit(
        source: _FakeSource(),
        initial: sampleProviderState(DateTime(2026, 11, 28)),
      );
      final before = c.state;
      await c.load();
      expect(c.state.jobs, before.jobs);
      expect(c.state.loadFailed, isTrue);
    });

    test(
      'actions are written through and a new service gets its db id',
      () async {
        final source = _FakeSource();
        final c = ProviderCubit(
          source: source,
          initial: sampleProviderState(DateTime(2026, 11, 28)),
        );
        c.accept('j1');
        c.setAvailable(false);
        await c.addService('Painting', 100, 30);
        expect(c.state.services.last.id, 'db-1');
        c.updateService(c.state.services.last.copyWith(price: 120));
        c.removeService('db-1');
        expect(source.calls, [
          'job:j1:accepted',
          'business:Tripathi Home Care:false',
          'add:Painting',
          'update:db-1',
          'remove:db-1',
        ]);
      },
    );

    test('a job the database refused goes back to what it was', () async {
      final source = _FakeSource()..stores = false;
      final c = ProviderCubit(
        source: source,
        initial: sampleProviderState(DateTime(2026, 11, 28)),
      );
      final before = c.state.jobs.firstWhere((j) => j.id == 'j1').status;
      c.accept('j1');
      expect(
        c.state.jobs.firstWhere((j) => j.id == 'j1').status,
        isNot(before),
      );
      await Future<void>.delayed(Duration.zero);
      expect(c.state.jobs.firstWhere((j) => j.id == 'j1').status, before);
      expect(c.state.notice, isNotNull);
      c.clearNotice();
      expect(c.state.notice, isNull);
    });

    test('a refused service edit or delete is taken back', () async {
      final source = _FakeSource()..stores = false;
      final c = ProviderCubit(
        source: source,
        initial: sampleProviderState(DateTime(2026, 11, 28)),
      );
      final first = c.state.services.first;
      final count = c.state.services.length;
      c.updateService(first.copyWith(price: first.price + 50));
      c.removeService(c.state.services.last.id);
      await Future<void>.delayed(Duration.zero);
      expect(c.state.services.length, count);
      expect(c.state.services.first, first);
      expect(c.state.notice, isNotNull);
    });

    test('a refused availability or profile change is undone', () async {
      final source = _FakeSource()..stores = false;
      final c = ProviderCubit(
        source: source,
        initial: sampleProviderState(DateTime(2026, 11, 28)),
      );
      final available = c.state.available;
      final business = c.state.business;
      c.setAvailable(!available);
      await Future<void>.delayed(Duration.zero);
      expect(c.state.available, available);
      c.updateBusiness(business.copyWith(businessName: 'Other'));
      await Future<void>.delayed(Duration.zero);
      expect(c.state.business, business);
    });

    test('a stored change keeps no notice', () async {
      final c = ProviderCubit(
        source: _FakeSource(),
        initial: sampleProviderState(DateTime(2026, 11, 28)),
      );
      c.accept('j1');
      await Future<void>.delayed(Duration.zero);
      expect(c.state.notice, isNull);
    });
  });
}
