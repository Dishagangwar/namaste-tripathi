import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/provider_models.dart';
import '../../data/repositories.dart';

class ProviderState extends Equatable {
  const ProviderState({
    required this.available,
    required this.jobs,
    required this.services,
    required this.reviews,
    required this.business,
    this.loadFailed = false,
    this.notice,
  });

  /// Before anything has loaded.
  static const empty = ProviderState(
    available: false,
    jobs: [],
    services: [],
    reviews: [],
    business: BusinessProfile(
      businessName: '',
      category: '',
      about: '',
      area: '',
    ),
  );

  /// The last read failed.
  final bool loadFailed;

  /// A one-off message for the screen to show, such as a change that could
  /// not be saved. The screen clears it once shown.
  final String? notice;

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

  /// A dash until someone has left a review, rather than a rating of zero.
  String get ratingLabel =>
      reviews.isEmpty ? '—' : averageRating.toStringAsFixed(1);

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  ProviderState copyWith({
    bool? available,
    List<JobRequest>? jobs,
    List<OfferedService>? services,
    List<ProviderReview>? reviews,
    BusinessProfile? business,
    bool? loadFailed,
    String? notice,
    bool clearNotice = false,
  }) => ProviderState(
    available: available ?? this.available,
    jobs: jobs ?? this.jobs,
    services: services ?? this.services,
    reviews: reviews ?? this.reviews,
    business: business ?? this.business,
    loadFailed: loadFailed ?? this.loadFailed,
    notice: clearNotice ? null : notice ?? this.notice,
  );

  @override
  List<Object?> get props => [
    available,
    jobs,
    services,
    reviews,
    business,
    loadFailed,
    notice,
  ];
}

/// Everything the service-provider side of the app works with.
///
/// [load] reads the signed-in provider's business, services and jobs from the
/// [ProviderSource], and every action is shown straight away and then written
/// through. [initial] and a null source are for tests.
class ProviderCubit extends Cubit<ProviderState> {
  ProviderCubit({
    DateTime Function()? clock,
    this._source,
    ProviderState initial = ProviderState.empty,
  }) : _now = clock ?? DateTime.now,
       super(initial);

  final DateTime Function() _now;
  final ProviderSource? _source;

  /// Ids the cubit invented while the database has not answered yet.
  static const _localPrefix = 'svc-';
  bool _isLocal(String id) => id.startsWith(_localPrefix);

  /// Reads the provider's workspace. A failed read keeps what is on screen
  /// and raises [ProviderState.loadFailed].
  Future<void> load() async {
    final source = _source;
    if (source == null) return;
    final workspace = await source.fetch();
    if (isClosed) return;
    if (workspace == null) {
      emit(state.copyWith(loadFailed: true));
      return;
    }
    emit(
      ProviderState(
        available: workspace.available,
        business: workspace.business,
        services: workspace.services,
        jobs: workspace.jobs,
        // Reviews of a provider belong to the public directory listing, not
        // to this workspace, so a real account starts without any.
        reviews: const [],
      ),
    );
  }

  /// Forgets the workspace of the account that is signing out.
  void reset() => emit(ProviderState.empty);

  /// Called by the screen once it has shown [ProviderState.notice].
  void clearNotice() {
    if (state.notice != null) emit(state.copyWith(clearNotice: true));
  }

  static const _notSaved = 'Could not save that change. It has been undone.';

  /// Waits for a write and, if it was refused, applies [undo] to the current
  /// state and tells the screen. Without a source there is nothing to wait for.
  void _write(
    Future<bool>? write,
    ProviderState Function(ProviderState current) undo,
  ) {
    write?.then((stored) {
      if (stored || isClosed) return;
      emit(undo(state).copyWith(notice: _notSaved));
    });
  }

  void _saveBusiness(ProviderState Function(ProviderState) undo) => _write(
    _source?.saveBusiness(state.business, available: state.available),
    undo,
  );

  void setAvailable(bool value) {
    final before = state.available;
    emit(state.copyWith(available: value));
    _saveBusiness((s) => s.copyWith(available: before));
  }

  void _setStatus(String id, JobStatus status, {DateTime? completedAt}) {
    final matching = state.jobs.where((j) => j.id == id);
    if (matching.isEmpty) return;
    final previous = matching.first;
    emit(
      state.copyWith(
        jobs: [
          for (final j in state.jobs)
            j.id == id
                ? j.copyWith(status: status, completedAt: completedAt)
                : j,
        ],
      ),
    );
    _write(
      _source?.setJobStatus(id, status, completedAt: completedAt),
      (s) =>
          s.copyWith(jobs: [for (final j in s.jobs) j.id == id ? previous : j]),
    );
  }

  void accept(String id) => _setStatus(id, JobStatus.accepted);
  void decline(String id) => _setStatus(id, JobStatus.declined);
  void start(String id) => _setStatus(id, JobStatus.inProgress);
  void complete(String id) =>
      _setStatus(id, JobStatus.completed, completedAt: _now());

  Future<void> addService(String name, double price, int minutes) async {
    final local = OfferedService(
      id: '$_localPrefix${_now().microsecondsSinceEpoch}',
      name: name.trim(),
      price: price,
      minutes: minutes,
    );
    emit(state.copyWith(services: [...state.services, local]));

    // Swap in the stored row so later edits address the database id.
    final stored = await _source?.addService(local);
    if (stored == null || isClosed) return;
    emit(
      state.copyWith(
        services: [
          for (final s in state.services)
            s.id == local.id ? stored.copyWith(active: s.active) : s,
        ],
      ),
    );
  }

  void updateService(OfferedService service) {
    final matching = state.services.where((s) => s.id == service.id);
    final previous = matching.isEmpty ? null : matching.first;
    emit(
      state.copyWith(
        services: [
          for (final s in state.services) s.id == service.id ? service : s,
        ],
      ),
    );
    if (_isLocal(service.id) || previous == null) return;
    _write(
      _source?.updateService(service),
      (s) => s.copyWith(
        services: [
          for (final item in s.services)
            item.id == service.id ? previous : item,
        ],
      ),
    );
  }

  void removeService(String id) {
    final index = state.services.indexWhere((s) => s.id == id);
    if (index < 0) return;
    final removed = state.services[index];
    emit(
      state.copyWith(
        services: state.services.where((s) => s.id != id).toList(),
      ),
    );
    if (_isLocal(id)) return;
    _write(
      _source?.removeService(id),
      (s) => s.copyWith(
        services: [...s.services]
          ..insert(index.clamp(0, s.services.length), removed),
      ),
    );
  }

  void updateBusiness(BusinessProfile business) {
    final before = state.business;
    emit(state.copyWith(business: business));
    _saveBusiness((s) => s.copyWith(business: before));
  }
}
