import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/session/session_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/backend.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/data/provider_models.dart';
import 'package:namaste_tripathi/data/remote/mappers.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/data/service_requests.dart';
import 'package:namaste_tripathi/features/providers/provider_detail_screen.dart';

import 'support/demo_sources.dart';

class _Requests implements ServiceRequestsSource {
  _Requests(this.userId);

  @override
  final String? userId;
  final sent = <({String provider, String service, String address})>[];

  @override
  Future<String?> create({
    required String providerId,
    required String service,
    required DateTime when,
    required String address,
    required String notes,
  }) async {
    sent.add((provider: providerId, service: service, address: address));
    return null;
  }

  @override
  Future<List<ServiceRequest>?> mine() async => const [];
}

class _Sources extends DemoSources {
  _Sources(this.requests);
  final _Requests requests;

  @override
  ServiceRequestsSource serviceRequests() => requests;
}

ServicePro _listed() => listedProviderFromRow(
  {
    'user_id': 'p1',
    'business_name': 'Sharma Electric',
    'category': 'Electricians',
    'about': 'Wiring and repairs.',
    'area': 'Noida',
  },
  const [
    OfferedService(id: 's1', name: 'Fan repair', price: 300, minutes: 45),
    OfferedService(id: 's2', name: 'Wiring check', price: 800, minutes: 90),
  ],
);

Future<_Requests> _open(WidgetTester tester, {String? signedInAs}) async {
  tester.view.physicalSize = const Size(380, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final requests = _Requests(signedInAs);
  Backend.sources = _Sources(requests);
  addTearDown(() => Backend.sources = DemoSources());

  await tester.pumpWidget(
    BlocProvider(
      create: (_) => SessionBloc(),
      child: MaterialApp(
        theme: buildAppTheme(),
        home: ProviderDetailScreen(pro: _listed()),
      ),
    ),
  );
  return requests;
}

void main() {
  test('a signed-up provider is shown as new, with their own prices', () {
    final pro = _listed();
    expect(pro.isListed, isTrue);
    expect(pro.rating, 0);
    expect(pro.reviews, 0);
    expect(pro.operatingArea, 'Noida');
    expect(pro.services.map((s) => s.price), [300, 800]);
  });

  testWidgets('the page shows services and no invented reviews', (
    tester,
  ) async {
    await _open(tester);

    expect(find.text('Fan repair'), findsOneWidget);
    expect(find.textContaining('₹300'), findsOneWidget);
    expect(find.text('No reviews yet.'), findsOneWidget);
    expect(find.text('Contact information'), findsNothing);
  });

  testWidgets('signed out, a request asks to sign in', (tester) async {
    final requests = await _open(tester);

    await tester.tap(find.text('Request a service'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sign in to send'), findsOneWidget);
    expect(requests.sent, isEmpty);
  });

  testWidgets('a customer sends a request for a chosen service', (
    tester,
  ) async {
    final requests = await _open(tester, signedInAs: 'customer');

    await tester.tap(find.text('Request a service'));
    await tester.pumpAndSettle();

    // Nothing is sent without a time and an address.
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pick a day'), findsWidgets);
    expect(requests.sent, isEmpty);

    await tester.tap(find.text('Wiring check'));
    await tester.tap(find.text('Pick a day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pick a time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Address'),
      'Sector 62, Noida',
    );
    await tester.tap(find.text('Send request'));
    await tester.pumpAndSettle();

    final sent = requests.sent.single;
    expect(sent.provider, 'p1');
    expect(sent.service, 'Wiring check');
    expect(sent.address, 'Sector 62, Noida');
    // Back on the provider's page, with the confirmation.
    expect(find.textContaining('Request sent'), findsOneWidget);
  });

  testWidgets('a provider cannot request their own listing', (tester) async {
    final requests = await _open(tester, signedInAs: 'p1');

    await tester.tap(find.text('Request a service'));
    await tester.pumpAndSettle();

    expect(find.textContaining('your own listing'), findsOneWidget);
    expect(requests.sent, isEmpty);
  });
}
