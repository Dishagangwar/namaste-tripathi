import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../bloc/session/session_bloc.dart';
import 'places.dart';

/// Where to search around: the pin the user dropped, else the address they
/// chose, else where the phone is. Null if none of those can be had.
Future<GeoPoint?> locateForSearch(SessionState session) async {
  final latitude = session.latitude;
  final longitude = session.longitude;
  if (latitude != null && longitude != null) {
    return (latitude: latitude, longitude: longitude);
  }
  try {
    if (session.addressChosen) {
      final found = await Geocoding().locationFromAddress(session.address);
      if (found.isNotEmpty) {
        return (
          latitude: found.first.latitude,
          longitude: found.first.longitude,
        );
      }
    }
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    final position = await Geolocator.getCurrentPosition();
    return (latitude: position.latitude, longitude: position.longitude);
  } catch (_) {
    return null;
  }
}
