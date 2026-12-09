import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../bloc/nearby/nearby_cubit.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/places.dart';

/// Google requires its data to be credited wherever it is shown.
const _attribution = 'Data from Google Maps';

String _plural(PlaceKind kind) =>
    kind == PlaceKind.hotel ? 'hotels' : 'restaurants';

String? _distance(GeoPoint? from, NearbyPlace place) {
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

String _summary(NearbyPlace p, [String? distance]) => [
  if (p.rating != null) '★ ${p.rating} (${p.ratingCount})',
  ?distance,
  if (p.openNow != null) p.openNow! ? 'Open now' : 'Closed',
].join(' • ');

class NearbyPlaces extends StatelessWidget {
  const NearbyPlaces({
    super.key,
    required this.onRetry,
    this.kind = PlaceKind.restaurant,
  });

  final VoidCallback onRetry;
  final PlaceKind kind;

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
        'Could not load ${_plural(kind)} right now.',
        onRetry: onRetry,
      ),
      NearbyStatus.ready when state.places.isEmpty => _Message(
        'No ${_plural(kind)} found.',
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
            kind: kind,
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
  const _PlaceCard({required this.kind, required this.place, this.distance});

  final PlaceKind kind;
  final NearbyPlace place;
  final String? distance;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(12),
    onTap: () => Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            NearbyPlaceScreen(kind: kind, place: place, distance: distance),
      ),
    ),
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

/// Details and directions. Nothing to order or book: Google has no menu or
/// room availability for these places.
class NearbyPlaceScreen extends StatelessWidget {
  const NearbyPlaceScreen({
    super.key,
    required this.kind,
    required this.place,
    this.distance,
  });

  final PlaceKind kind;
  final NearbyPlace place;
  final String? distance;

  Future<void> _directions(BuildContext context) async {
    final uri = Uri.tryParse(place.mapsUrl);
    var opened = false;
    if (uri != null && uri.hasScheme) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened && context.mounted) {
      showAppSnack(context, 'Could not open Google Maps.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(kind.label)),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        SizedBox(
          height: 210,
          child: AppImage(place.photoUrl ?? '', radius: AppRadius.card),
        ),
        if (place.photoCredit != null) ...[
          const SizedBox(height: 4),
          Text(
            'Photo: ${place.photoCredit}',
            style: TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          place.name,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(_summary(place, distance)),
        const SizedBox(height: 6),
        Text(place.address, style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () => _directions(context),
          icon: const Icon(Icons.directions_rounded),
          label: const Text('Directions'),
        ),
        const SizedBox(height: 12),
        Text(
          '${kind == PlaceKind.hotel ? 'Booking' : 'Online ordering'} is not '
          'available for this ${kind.label.toLowerCase()}.\n'
          '$_attribution',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      ],
    ),
  );
}
