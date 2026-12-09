/// What to look for. [apiType] is the Google Places type sent to the server.
enum PlaceKind {
  restaurant('restaurant', 'Restaurant'),
  hotel('lodging', 'Hotel');

  const PlaceKind(this.apiType, this.label);
  final String apiType;
  final String label;
}

/// A real restaurant or hotel from Google Places. Discovery only: there is no
/// menu or room to book. Held in memory and never stored, as Google's terms
/// require.
class NearbyPlace {
  const NearbyPlace({
    required this.id,
    required this.name,
    required this.address,
    required this.category,
    required this.mapsUrl,
    this.latitude,
    this.longitude,
    this.rating,
    this.ratingCount = 0,
    this.openNow,
    this.photoUrl,
    this.photoCredit,
  });

  factory NearbyPlace.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key]?.toString() ?? '';
    double? number(String key) => (json[key] as num?)?.toDouble();
    return NearbyPlace(
      id: text('id'),
      name: text('name'),
      address: text('address'),
      category: text('category'),
      mapsUrl: text('mapsUrl'),
      latitude: number('latitude'),
      longitude: number('longitude'),
      rating: number('rating'),
      ratingCount: number('ratingCount')?.toInt() ?? 0,
      openNow: json['openNow'] as bool?,
      photoUrl: json['photoUrl'] as String?,
      photoCredit: json['photoCredit'] as String?,
    );
  }

  final String id;
  final String name;
  final String address;
  final String category;
  final String mapsUrl;
  final double? latitude;
  final double? longitude;
  final double? rating;
  final int ratingCount;
  final bool? openNow;
  final String? photoUrl;
  final String? photoCredit;
}

/// A point on the map.
typedef GeoPoint = ({double latitude, double longitude});
