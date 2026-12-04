import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import '../../data/models.dart';
import '../../data/backend.dart';
import '../../data/repositories.dart';

part 'catalog_event.dart';
part 'catalog_state.dart';

/// Owns the catalogue for the whole app.
///
/// A failed read keeps whatever was already loaded; with nothing loaded the
/// state is [CatalogStatus.failed] and the UI offers a retry.
class CatalogBloc extends Bloc<CatalogEvent, CatalogState> {
  CatalogBloc({CatalogSource? repository})
    : repository = repository ?? Backend.catalog(),
      super(CatalogState.initial()) {
    on<CatalogRequested>(_onRequested);
    on<CatalogRefreshed>(_onRefreshed);
  }

  final CatalogSource repository;
  bool _loadedOnce = false;

  Future<void> _onRequested(
    CatalogRequested event,
    Emitter<CatalogState> emit,
  ) async {
    if (_loadedOnce) return;
    await _load(emit);
  }

  Future<void> _onRefreshed(
    CatalogRefreshed event,
    Emitter<CatalogState> emit,
  ) => _load(emit);

  Future<void> _load(Emitter<CatalogState> emit) async {
    emit(state.copyWith(status: CatalogStatus.loading));
    try {
      final data = await repository.fetch();
      _loadedOnce = true;
      emit(CatalogState._fromData(data, CatalogStatus.ready));
    } catch (_) {
      emit(state.copyWith(status: CatalogStatus.failed));
    }
  }
}
