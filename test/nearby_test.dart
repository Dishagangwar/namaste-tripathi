import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/nearby/nearby_cubit.dart';
import 'package:namaste_tripathi/data/places.dart';
import 'package:namaste_tripathi/data/repositories.dart';

const GeoPoint _here = (latitude: 28.7, longitude: 77.4);

NearbyRestaurant _place(String name) => NearbyRestaurant.fromJson({
  'id': name,
  'name': name,
  'rating': 4,
  'ratingCount': 10,
});

class _Source implements PlacesSource {
  final pending = <String, Completer<List<NearbyRestaurant>?>>{};

  @override
  Future<List<NearbyRestaurant>?> search({String query = '', GeoPoint? near}) =>
      (pending[query] = Completer()).future;
}

void main() {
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
}
