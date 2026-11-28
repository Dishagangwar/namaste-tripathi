/// Where a customer's request is in the provider's hands.
enum JobStatus { requested, accepted, inProgress, completed, declined }

/// A booking a customer has asked this provider to take.
class JobRequest {
  const JobRequest({
    required this.id,
    required this.customer,
    required this.service,
    required this.scheduledFor,
    required this.address,
    required this.amount,
    this.notes = '',
    this.status = JobStatus.requested,
    this.completedAt,
  });

  final String id;
  final String customer;
  final String service;
  final DateTime scheduledFor;
  final String address;
  final double amount;
  final String notes;
  final JobStatus status;

  /// Set when the job is marked complete; earnings are counted from it.
  final DateTime? completedAt;

  JobRequest copyWith({JobStatus? status, DateTime? completedAt}) =>
      JobRequest(
        id: id,
        customer: customer,
        service: service,
        scheduledFor: scheduledFor,
        address: address,
        amount: amount,
        notes: notes,
        status: status ?? this.status,
        completedAt: completedAt ?? this.completedAt,
      );

  bool get isOpen =>
      status == JobStatus.accepted || status == JobStatus.inProgress;
}

/// Something the provider offers, with a price customers see.
class OfferedService {
  const OfferedService({
    required this.id,
    required this.name,
    required this.price,
    required this.minutes,
    this.active = true,
  });

  final String id;
  final String name;
  final double price;
  final int minutes;
  final bool active;

  OfferedService copyWith({
    String? name,
    double? price,
    int? minutes,
    bool? active,
  }) =>
      OfferedService(
        id: id,
        name: name ?? this.name,
        price: price ?? this.price,
        minutes: minutes ?? this.minutes,
        active: active ?? this.active,
      );
}

/// A customer's review of the provider.
class ProviderReview {
  const ProviderReview({
    required this.customer,
    required this.rating,
    required this.comment,
    required this.when,
  });

  final String customer;
  final int rating;
  final String comment;
  final String when;
}

/// The business details customers see on the provider's page.
class BusinessProfile {
  const BusinessProfile({
    required this.businessName,
    required this.category,
    required this.about,
    required this.area,
  });

  final String businessName;
  final String category;
  final String about;
  final String area;

  BusinessProfile copyWith({
    String? businessName,
    String? category,
    String? about,
    String? area,
  }) =>
      BusinessProfile(
        businessName: businessName ?? this.businessName,
        category: category ?? this.category,
        about: about ?? this.about,
        area: area ?? this.area,
      );
}
