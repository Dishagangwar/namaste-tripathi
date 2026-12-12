import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../repositories.dart';
import '../service_requests.dart';
import 'mappers.dart';
import 'supabase_service.dart';

/// Requests a customer has sent to providers: rows in `provider_jobs`. The
/// price and the customer's name are set by the database, not sent.
class ServiceRequestsRepository implements ServiceRequestsSource {
  const ServiceRequestsRepository();

  @override
  String? get userId =>
      SupabaseService.isReady ? SupabaseService.currentUser?.id : null;

  @override
  Future<String?> create({
    required String providerId,
    required String service,
    required DateTime when,
    required String address,
    required String notes,
  }) async {
    final user = userId;
    if (user == null) return 'Sign in to send a request.';
    try {
      await SupabaseService.client.from('provider_jobs').insert({
        'provider_id': providerId,
        'customer_id': user,
        'service': service,
        'scheduled_for': when.toUtc().toIso8601String(),
        'address': address,
        'notes': notes,
        'status': 'requested',
      });
      return null;
    } catch (error) {
      debugPrint('Supabase: service request failed — $error');
      // The database's own checks explain themselves.
      if (error is PostgrestException && error.code == '23514') {
        return error.message;
      }
      return 'Could not send the request. Try again.';
    }
  }

  @override
  Future<List<ServiceRequest>?> mine() async {
    final user = userId;
    if (user == null) return null;
    try {
      final rows = await SupabaseService.client
          .from('provider_jobs')
          .select()
          .eq('customer_id', user)
          .order('created_at', ascending: false);
      return [
        for (final row in rows)
          serviceRequestFromRow(Map<String, dynamic>.from(row as Map)),
      ];
    } catch (error) {
      debugPrint('Supabase: requests fetch failed — $error');
      return null;
    }
  }
}
