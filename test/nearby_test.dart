import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/nearby/nearby_cubit.dart';
import 'package:namaste_tripathi/bloc/session/session_bloc.dart';
import 'package:namaste_tripathi/data/places.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/core/theme.dart';
import 'package:namaste_tripathi/features/shell/nearby_places.dart';

const GeoPoint _here = (latitude: 28.7, longitude: 77.4);

NearbyPlace _place(String name) => NearbyPlace.fromJson({
  'id': name,
  'name': name,
  'rating': 4,
  'ratingCount': 10,
});

class _Source implements PlacesSource {
  final pending = <String, Completer<List<NearbyPlace>?>>{};
  final kinds = <PlaceKind>[];

  @override
  Future<List<NearbyPlace>?> search({
    PlaceKind kind = PlaceKind.restaurant,
    String query = '',
    GeoPoint? near,
  }) {
    kinds.add(kind);
    return (pending[query] = Completer()).future;
  }
}

void main() {
  testWidgets('a result opens details with credit and no cart', (tester) async {
    tester.view.physicalSize = const Size(380, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final source = _Source();
    final cubit = NearbyCubit(source: source, locate: () async => _here);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: NearbyPlaces(onRetry: () {}),
          ),
        ),
      ),
    );
    cubit.search();
    await tester.pump();
    source.pending['']!.complete([
      _place('A Very Long Restaurant Name That Has To Wrap Onto Two Lines'),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Data from Google Maps'), findsOneWidget);
    await tester.tap(find.textContaining('A Very Long'));
    await tester.pumpAndSettle();

    expect(find.text('Directions'), findsOneWidget);
    expect(find.textContaining('Online ordering is not'), findsOneWidget);
  });

  testWidgets('a hotel says booking is unavailable and asks as a hotel', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(380, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final source = _Source();
    final cubit = NearbyCubit(
      source: source,
      kind: PlaceKind.hotel,
      locate: () async => _here,
    );
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: NearbyPlaces(kind: PlaceKind.hotel, onRetry: () {}),
          ),
        ),
      ),
    );
    cubit.search();
    await tester.pump();
    expect(source.kinds, [PlaceKind.hotel]);
    source.pending['']!.complete([_place('Grand Stay')]);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Grand Stay'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Booking is not available'), findsOneWidget);
    expect(find.textContaining('Online ordering'), findsNothing);
  });

  test('a slow earlier search does not overwrite a newer one', () async {
    final source = _Source();
    final cubit = NearbyCubit(source: source, locate: () async => _here);

    final first = cubit.search('dosa');
    await pumpEventQueue();
    final second = cubit.search('pizza');
    await pumpEventQueue();
    source.pending['pizza']!.complete([_place('Pizza')]);
    source.pending['dosa']!.complete([_place('Dosa')]);
    await Future.wait([first, second]);

    expect(cubit.state.places.single.name, 'Pizza');
    await cubit.close();
  });

  test('without a location, near-me asks for one but a term works', () async {
    final source = _Source();
    final cubit = NearbyCubit(source: source, locate: () async => null);

    await cubit.search();
    expect(cubit.state.status, NearbyStatus.needsLocation);
    expect(source.pending, isEmpty);

    final typed = cubit.search('dosa');
    await pumpEventQueue();
    source.pending['dosa']!.complete(null);
    await typed;
    expect(cubit.state.status, NearbyStatus.failed);
    await cubit.close();
  });

  test('a new address drops the old coordinates', () async {
    final bloc = SessionBloc()
      ..add(
        const SessionLocationChanged('Pin', 'A', latitude: 1, longitude: 2),
      );
    await bloc.stream.firstWhere((s) => s.latitude == 1);

    bloc.add(const SessionLocationChanged('Home', 'B'));
    await bloc.stream.firstWhere((s) => s.address == 'B');
    expect(bloc.state.latitude, isNull);
    expect(bloc.state.addressChosen, isTrue);
    await bloc.close();
  });
}
