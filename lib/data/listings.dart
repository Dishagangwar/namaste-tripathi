import 'dart:typed_data';

/// One picture chosen for a listing.
typedef ListingPhoto = ({Uint8List bytes, String extension});

/// A property an owner is about to post.
class ListingDraft {
  const ListingDraft({
    required this.title,
    required this.location,
    required this.description,
    required this.forRent,
    required this.amount,
    required this.beds,
    required this.baths,
    required this.area,
    required this.phone,
    required this.photos,
  });

  final String title;
  final String location;
  final String description;
  final bool forRent;

  /// The sale price, or the monthly rent when [forRent].
  final int amount;
  final int beds;
  final int baths;
  final int area;
  final String phone;
  final List<ListingPhoto> photos;
}
