import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:namaste_tripathi/bloc/route/route_cubit.dart';
import 'package:namaste_tripathi/data/places.dart';
import 'package:namaste_tripathi/data/repositories.dart';
import 'package:namaste_tripathi/data/route_estimate.dart';

const GeoPoint _here = (latitude: 28.7, longitude: 77.4);

class _Source implements RoutesSource {
  final pending = <String, Completer<RouteResult>>{};

  @override
  Future<RouteResult> estimate({
    required GeoPoint origin,
    required String destination,
  }) => (pending[destination] = Completer()).future;
}

RouteResult _km(double km) =>
    (estimate: RouteEstimate(distanceKm: km, minutes: 10), notFound: false);

void main() {
  test('only a usable distance is offered for pricing', () async {
    final source = _Source();
    final cubit = RouteCubit(source: source);

    Future<RouteStatus> ask(String to, RouteResult answer) async {
      final done = cubit.request(to, () async => _here);
      await pumpEventQueue();
      source.pending[to]!.complete(answer);
      await done;
      return cubit.state.status;
    }

    expect(await ask('a', _km(4)), RouteStatus.ready);
    expect(await ask('b', _km(240)), RouteStatus.tooFar);
    expect(cubit.state.estimate, isNull);
    expect(
      await ask('c', (estimate: null, notFound: true)),
      RouteStatus.notFound,
    );

    await cubit.request('d', () async => null);
    expect(cubit.state.status, RouteStatus.needsLocation);
    await cubit.close();
  });

  test('an answer for an edited destination is dropped', () async {
    final source = _Source();
    final cubit = RouteCubit(source: source);

    final old = cubit.request('old', () async => _here);
    await pumpEventQueue();
    cubit.reset();
    source.pending['old']!.complete(_km(4));
    await old;

    expect(cubit.state.status, RouteStatus.idle);
    await cubit.close();
  });
}
