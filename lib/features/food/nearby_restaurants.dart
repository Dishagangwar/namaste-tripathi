import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';

import '../../bloc/nearby/nearby_cubit.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/places.dart';

/// Google requires its data to be credited wherever it is shown.
const _attribution = 'Restaurant data from Google Maps';

String? _distance(GeoPoint? from, NearbyRestaurant place) {
  final latitude = place.latitude;
  final longitude = place.longitude;
  if (from == null || latitude == null || longitude == null) return null;
  final metres = Geolocator.distanceBetween(
    from.latitude,
    from.longitude,
    latitude,
    longitude,
  );
  return metres < 1000
      ? '${metres.round()} m'
      : '${(metres / 1000).toStringAsFixed(1)} km';
}

String _summary(NearbyRestaurant p, [String? distance]) => [
  if (p.rating != null) '★ ${p.rating} (${p.ratingCount})',
  ?distance,
  if (p.openNow != null) p.openNow! ? 'Open now' : 'Closed',
].join(' • ');

class NearbyRestaurants extends StatelessWidget {
  const NearbyRestaurants({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<NearbyCubit>().state;

    return switch (state.status) {
      NearbyStatus.loading => const Center(child: CircularProgressIndicator()),
      NearbyStatus.needsLocation => _Message(
        'Allow location access, or search by name or area.',
        onRetry: onRetry,
      ),
      NearbyStatus.failed => _Message(
        'Could not load restaurants right now.',
        onRetry: onRetry,
      ),
      NearbyStatus.ready when state.places.isEmpty => const _Message(
        'No restaurants found.',
      ),
      NearbyStatus.ready => ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        // One extra row for the credit.
        itemCount: state.places.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (_, i) {
          if (i == state.places.length) {
            return Center(
              child: Text(
                _attribution,
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            );
          }
          final place = state.places[i];
          return _PlaceCard(
            place: place,
            distance: _distance(state.origin, place),
          );
        },
      ),
    };
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({required this.place, this.distance});

  final NearbyRestaurant place;
  final String? distance;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        SizedBox(
          width: 76,
          height: 76,
          child: AppImage(place.photoUrl ?? '', radius: 12),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                place.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                place.category,
                style: TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
              const SizedBox(height: 3),
              Text(
                _summary(place, distance),
                style: TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
