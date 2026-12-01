import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/provider_models.dart';

class ProviderState extends Equatable {
  const ProviderState({
    required this.available,
    required this.jobs,
    required this.services,
    required this.reviews,
    required this.business,
  });

  /// Whether the provider is taking new requests.
  final bool available;
  final List<JobRequest> jobs;
  final List<OfferedService> services;
  final List<ProviderReview> reviews;
  final BusinessProfile business;

  Iterable<JobRequest> _where(JobStatus s) => jobs.where((j) => j.status == s);

  List<JobRequest> get requests => _where(JobStatus.requested).toList();
  List<JobRequest> get openJobs =>
      jobs.where((j) => j.isOpen).toList()
        ..sort((a, b) => a.scheduledFor.compareTo(b.scheduledFor));
  List<JobRequest> get completed =>
      _where(JobStatus.completed).toList()
        ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));

  double get totalEarned => completed.fold(0, (sum, j) => sum + j.amount);

  double earnedOn(DateTime day) => completed
      .where((j) => _sameDay(j.completedAt!, day))
      .fold(0.0, (sum, j) => sum + j.amount);

  /// Earnings for the seven days ending [today], oldest first.
  List<(DateTime, double)> lastSevenDays(DateTime today) => [
    for (var i = 6; i >= 0; i--)
      (
        DateTime(today.year, today.month, today.day - i),
        earnedOn(DateTime(today.year, today.month, today.day - i)),
      ),
  ];

  double get averageRating => reviews.isEmpty
      ? 0
      : reviews.fold<int>(0, (s, r) => s + r.rating) / reviews.length;

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  ProviderState copyWith({
    bool? available,
    List<JobRequest>? jobs,
    List<OfferedService>? services,
    List<ProviderReview>? reviews,
    BusinessProfile? business,
  }) => ProviderState(
    available: available ?? this.available,
    jobs: jobs ?? this.jobs,
    services: services ?? this.services,
    reviews: reviews ?? this.reviews,
    business: business ?? this.business,
  );

  @override
  List<Object?> get props => [available, jobs, services, reviews, business];
}

/// Everything the service-provider side of the app works with.
///
/// There is no provider backend yet, so this starts from a sample workload
/// (see [ProviderCubit.sample]) and every action changes it in memory. When
/// a backend exists, this is the one place that needs to talk to it.
class ProviderCubit extends Cubit<ProviderState> {
  ProviderCubit({DateTime Function()? clock})
    : _now = clock ?? DateTime.now,
      super(_seed((clock ?? DateTime.now)()));

  final DateTime Function() _now;

  void setAvailable(bool value) => emit(state.copyWith(available: value));

  void _setStatus(String id, JobStatus status, {DateTime? completedAt}) => emit(
    state.copyWith(
      jobs: [
        for (final j in state.jobs)
          j.id == id ? j.copyWith(status: status, completedAt: completedAt) : j,
      ],
    ),
  );

  void accept(String id) => _setStatus(id, JobStatus.accepted);
  void decline(String id) => _setStatus(id, JobStatus.declined);
  void start(String id) => _setStatus(id, JobStatus.inProgress);
  void complete(String id) =>
      _setStatus(id, JobStatus.completed, completedAt: _now());

  void addService(String name, double price, int minutes) => emit(
    state.copyWith(
      services: [
        ...state.services,
        OfferedService(
          id: 'svc-${_now().microsecondsSinceEpoch}',
          name: name.trim(),
          price: price,
          minutes: minutes,
        ),
      ],
    ),
  );

  void updateService(OfferedService service) => emit(
    state.copyWith(
      services: [
        for (final s in state.services) s.id == service.id ? service : s,
      ],
    ),
  );

  void removeService(String id) => emit(
    state.copyWith(services: state.services.where((s) => s.id != id).toList()),
  );

  void updateBusiness(BusinessProfile business) =>
      emit(state.copyWith(business: business));

  static ProviderState _seed(DateTime now) {
    DateTime at(int dayOffset, int hour) =>
        DateTime(now.year, now.month, now.day + dayOffset, hour);

    JobRequest done(
      String id,
      String who,
      String what,
      int daysAgo,
      double amount,
    ) => JobRequest(
      id: id,
      customer: who,
      service: what,
      scheduledFor: at(-daysAgo, 11),
      address: 'Rajnagar Extension',
      amount: amount,
      status: JobStatus.completed,
      completedAt: at(-daysAgo, 13),
    );

    return ProviderState(
      available: true,
      business: const BusinessProfile(
        businessName: 'Tripathi Home Care',
        category: 'Home Services',
        about: 'Trusted repairs and maintenance for homes across the city.',
        area: 'Rajnagar Extension and nearby sectors',
      ),
      services: const [
        OfferedService(
          id: 's1',
          name: 'Pipe leak repair',
          price: 450,
          minutes: 60,
        ),
        OfferedService(
          id: 's2',
          name: 'Fan installation',
          price: 300,
          minutes: 45,
        ),
        OfferedService(
          id: 's3',
          name: 'Full home deep clean',
          price: 2200,
          minutes: 240,
        ),
        OfferedService(
          id: 's4',
          name: 'Geyser service',
          price: 600,
          minutes: 60,
          active: false,
        ),
      ],
      reviews: const [
        ProviderReview(
          customer: 'Neha Verma',
          rating: 5,
          comment: 'Arrived on time and fixed the leak in under an hour.',
          when: '2 days ago',
        ),
        ProviderReview(
          customer: 'Rohit Sharma',
          rating: 4,
          comment: 'Good work, a little late but he called ahead.',
          when: '1 week ago',
        ),
        ProviderReview(
          customer: 'Priya Singh',
          rating: 5,
          comment: 'Very professional and left everything tidy.',
          when: '2 weeks ago',
        ),
      ],
      jobs: [
        JobRequest(
          id: 'j1',
          customer: 'Aarav Mehta',
          service: 'Pipe leak repair',
          scheduledFor: at(0, 16),
          address: 'B-14, Diya Green City',
          amount: 450,
          notes: 'Kitchen sink is dripping constantly.',
        ),
        JobRequest(
          id: 'j2',
          customer: 'Kavya Nair',
          service: 'Full home deep clean',
          scheduledFor: at(1, 10),
          address: '22, Lake View Apartments',
          amount: 2200,
          notes: '3 BHK, please bring your own supplies.',
        ),
        JobRequest(
          id: 'j3',
          customer: 'Imran Khan',
          service: 'Fan installation',
          scheduledFor: at(0, 18),
          address: '7, Sector 4',
          amount: 300,
          status: JobStatus.accepted,
        ),
        done('j4', 'Neha Verma', 'Pipe leak repair', 0, 450),
        done('j5', 'Rohit Sharma', 'Fan installation', 1, 300),
        done('j6', 'Priya Singh', 'Full home deep clean', 2, 2200),
        done('j7', 'Sanjay Gupta', 'Pipe leak repair', 4, 450),
        done('j8', 'Meera Joshi', 'Fan installation', 5, 300),
        done('j9', 'Dev Malhotra', 'Pipe leak repair', 6, 450),
      ],
    );
  }
}
