import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/catalog/catalog_bloc.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/data/backend.dart';
import 'package:namaste_tripathi/data/listings.dart';
import 'package:namaste_tripathi/data/models.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/features/realestate/list_property_screen.dart';

import 'support/demo_sources.dart';

class _Listings implements ListingsSource {
  final published = <ListingDraft>[];

  @override
  String? get userId => 'me';
  @override
  Future<String?> publish(ListingDraft draft) async {
    published.add(draft);
    return null;
  }

  @override
  Future<bool> remove(Property property) async => true;
  @override
  Future<String?> phoneFor(String propertyId) async => null;
}

class _Sources extends DemoSources {
  _Sources(this.fake);
  final _Listings fake;

  @override
  ListingsSource listings() => fake;
}

void main() {
  testWidgets('a listing is validated, then published', (tester) async {
    tester.view.physicalSize = const Size(380, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final listings = _Listings();
    Backend.sources = _Sources(listings);
    addTearDown(() => Backend.sources = DemoSources());

    final catalog = CatalogBloc();
    addTearDown(catalog.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: catalog,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ListPropertyScreen(
                    pickPhotos: () async => [
                      (bytes: Uint8List(1), extension: 'jpg'),
                    ],
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    Future<void> press(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await press('Publish listing');
    expect(listings.published, isEmpty);
    expect(find.text('Give it a title'), findsOneWidget);

    Future<void> fill(String label, String value) async {
      final field = find.widgetWithText(TextFormField, label);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }

    await press('For rent');
    await fill('Title', 'Two BHK flat');
    await fill('Area and city', 'Sector 62, Noida');
    await fill('Monthly rent (₹)', '18000');
    await fill('Bedrooms', '2');
    await fill('Bathrooms', '2');
    await fill('Area (sq ft)', '900');
    await fill('Contact phone', '+91 9876543210');
    await press('Add photos');
    await press('Publish listing');

    final sent = listings.published.single;
    expect(sent.forRent, isTrue);
    expect(sent.amount, 18000);
    expect(sent.photos, hasLength(1));
    expect(find.text('open'), findsOneWidget);
  });
}
