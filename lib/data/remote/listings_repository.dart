import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../listings.dart';
import '../models.dart';
import '../repositories.dart';
import 'supabase_service.dart';

/// Owner listings: rows in `properties`, photos in the `property-photos`
/// bucket, and the phone number in `property_contacts`.
class ListingsRepository implements ListingsSource {
  const ListingsRepository();

  static const _bucket = 'property-photos';

  @override
  String? get userId =>
      SupabaseService.isReady ? SupabaseService.currentUser?.id : null;

  @override
  Future<String?> publish(ListingDraft draft) async {
    final user = userId;
    if (user == null) return 'Sign in to list a property.';

    final client = SupabaseService.client;
    final storage = client.storage.from(_bucket);
    final uploaded = <String>[];
    try {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      for (final (i, photo) in draft.photos.indexed) {
        final path = '$user/${stamp}_$i.${photo.extension}';
        await storage.uploadBinary(
          path,
          photo.bytes,
          fileOptions: FileOptions(
            contentType:
                'image/${photo.extension == 'jpg' ? 'jpeg' : photo.extension}',
          ),
        );
        uploaded.add(path);
      }

      final row = await client
          .from('properties')
          .insert({
            'owner_id': user,
            'name': draft.title,
            'location': draft.location,
            'description': draft.description,
            'for_rent': draft.forRent,
            'price': draft.forRent ? 0 : draft.amount,
            'monthly_rent': draft.forRent ? draft.amount : 0,
            'beds': draft.beds,
            'baths': draft.baths,
            'area': draft.area,
            'gallery': [for (final p in uploaded) storage.getPublicUrl(p)],
          })
          .select('id')
          .single();

      try {
        await client.from('property_contacts').insert({
          'property_id': row['id'],
          'phone': draft.phone,
        });
      } catch (_) {
        // A listing nobody can respond to is worse than none.
        await client.from('properties').delete().eq('id', row['id'] as String);
        rethrow;
      }
      return null;
    } catch (error) {
      debugPrint('Supabase: publishing a listing failed — $error');
      await _discard(uploaded);
      // The database's own checks explain themselves.
      if (error is PostgrestException && error.code == '23514') {
        return error.message;
      }
      return 'Could not publish the listing. Try again.';
    }
  }

  @override
  Future<bool> remove(Property property) async {
    if (userId == null) return false;
    try {
      final gone = await SupabaseService.client
          .from('properties')
          .delete()
          .eq('id', property.id)
          .select('id');
      if (gone.isEmpty) return false;
      const marker = '/$_bucket/';
      await _discard([
        for (final url in property.gallery)
          if (url.contains(marker)) url.split(marker).last,
      ]);
      return true;
    } catch (error) {
      debugPrint('Supabase: removing a listing failed — $error');
      return false;
    }
  }

  @override
  Future<String?> phoneFor(String propertyId) async {
    if (userId == null) return null;
    try {
      final row = await SupabaseService.client
          .from('property_contacts')
          .select('phone')
          .eq('property_id', propertyId)
          .maybeSingle();
      return row?['phone'] as String?;
    } catch (error) {
      debugPrint('Supabase: contact lookup failed — $error');
      return null;
    }
  }

  /// Photos left behind are only clutter, so a failure here is ignored.
  Future<void> _discard(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await SupabaseService.client.storage.from(_bucket).remove(paths);
    } catch (_) {}
  }
}
