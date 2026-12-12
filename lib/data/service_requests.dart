import 'provider_models.dart';

/// A job a customer has asked a provider to do.
class ServiceRequest {
  const ServiceRequest({
    required this.id,
    required this.providerId,
    required this.service,
    required this.scheduledFor,
    required this.address,
    required this.amount,
    required this.status,
  });

  final String id;
  final String providerId;
  final String service;
  final DateTime scheduledFor;
  final String address;
  final double amount;
  final JobStatus status;
}
