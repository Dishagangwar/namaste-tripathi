import 'package:flutter/foundation.dart';

import '../provider_models.dart';
import '../repositories.dart';
import 'mappers.dart';
import 'supabase_service.dart';

/// The provider workspace in Supabase. Every table is owner-scoped by RLS, so
/// no read here filters by user id -- the database does.
class ProviderRepository implements ProviderSource {
  const ProviderRepository();

  bool get isLive => SupabaseService.isReady && SupabaseService.isSignedIn;

  @override
  Future<ProviderWorkspace?> fetch() async {
    if (!isLive) return null;
    try {
      final client = SupabaseService.client;
      final results = await Future.wait([
        client.from('provider_businesses').select().maybeSingle(),
        client.from('provider_services').select().order('created_at'),
        client.from('provider_jobs').select().order('scheduled_for'),
      ]);
      final business = results[0] as Map<String, dynamic>?;
      return ProviderWorkspace(
        business: business == null
            ? const BusinessProfile(
                businessName: '',
                category: '',
                about: '',
                area: '',
              )
            : businessFromRow(business),
        available: business == null
            ? true
            : boolean(business, 'available', true),
        services: [
          for (final r in results[1] as List)
            offeredServiceFromRow(Map<String, dynamic>.from(r as Map)),
        ],
        jobs: [
          for (final r in results[2] as List)
            jobFromRow(Map<String, dynamic>.from(r as Map)),
        ],
      );
    } catch (error) {
      debugPrint('Supabase: provider fetch failed — $error');
      return null;
    }
  }

  @override
  Future<bool> saveBusiness(
    BusinessProfile business, {
    required bool available,
  }) => _run('business save', () async {
    await SupabaseService.client
        .from('provider_businesses')
        .upsert(businessToRow(business, available), onConflict: 'user_id');
  });

  @override
  Future<OfferedService?> addService(OfferedService service) async {
    if (!isLive) return null;
    try {
      final row = await SupabaseService.client
          .from('provider_services')
          .insert(offeredServiceToRow(service))
          .select()
          .single();
      return offeredServiceFromRow(Map<String, dynamic>.from(row));
    } catch (error) {
      debugPrint('Supabase: service insert failed — $error');
      return null;
    }
  }

  @override
  Future<bool> updateService(OfferedService service) =>
      _run('service update', () async {
        await SupabaseService.client
            .from('provider_services')
            .update(offeredServiceToRow(service))
            .eq('id', service.id);
      });

  @override
  Future<bool> removeService(String id) => _run('service delete', () async {
    await SupabaseService.client
        .from('provider_services')
        .delete()
        .eq('id', id);
  });

  @override
  Future<bool> setJobStatus(
    String id,
    JobStatus status, {
    DateTime? completedAt,
  }) => _run('job update', () async {
    await SupabaseService.client
        .from('provider_jobs')
        .update({
          'status': jobStatusToWire(status),
          if (completedAt != null)
            'completed_at': completedAt.toUtc().toIso8601String(),
        })
        .eq('id', id);
  });

  /// True when the write went through. Without a live backend there is
  /// nothing to write, which is not a failure.
  Future<bool> _run(String what, Future<void> Function() body) async {
    if (!isLive) return true;
    try {
      await body();
      return true;
    } catch (error) {
      debugPrint('Supabase: provider $what failed — $error');
      return false;
    }
  }
}
