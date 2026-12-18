import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/models.dart';
import '../data/workouts_repository.dart';

class HistoryState {
  const HistoryState({
    this.items = const [],
    this.nextCursor,
    this.loading = false,
    this.reachedEnd = false,
    this.error,
    this.filters = const WorkoutFilters(),
  });

  final List<Workout> items;
  final String? nextCursor;
  final bool loading;
  final bool reachedEnd;
  final String? error;
  final WorkoutFilters filters;

  HistoryState copyWith({
    List<Workout>? items,
    String? nextCursor,
    bool? loading,
    bool? reachedEnd,
    String? error,
    WorkoutFilters? filters,
  }) => HistoryState(
    items: items ?? this.items,
    nextCursor: nextCursor,
    loading: loading ?? this.loading,
    reachedEnd: reachedEnd ?? this.reachedEnd,
    error: error,
    filters: filters ?? this.filters,
  );
}

/// Infinite scroll over cursor pagination (ADR-0008): each page asks for the
/// cursor the previous one returned, so inserts never shift or duplicate rows.
class HistoryController extends Notifier<HistoryState> {
  @override
  HistoryState build() {
    ref.watch(currentUserProvider);
    _generation++;
    _inFlight = false;
    Future.microtask(loadMore);
    return const HistoryState(loading: true);
  }

  bool _inFlight = false;

  /// Bumped when filters change: a page still in flight for the old filters
  /// must not be appended to the new list.
  int _generation = 0;

  Future<void> loadMore() async {
    if (state.reachedEnd || _inFlight) return;
    _inFlight = true;
    final generation = _generation;
    final cursor = state.nextCursor;
    state = state.copyWith(loading: true, nextCursor: cursor);
    try {
      final page = await ref
          .read(workoutsRepositoryProvider)
          .page(cursor: cursor, filters: state.filters);
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(
        items: [...state.items, ...page.items],
        nextCursor: page.nextCursor,
        loading: false,
        reachedEnd: page.nextCursor == null,
      );
    } catch (e) {
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(loading: false, nextCursor: cursor, error: describeError(e));
    } finally {
      if (generation == _generation) _inFlight = false;
    }
  }

  Future<void> applyFilters(WorkoutFilters filters) async {
    _generation++;
    _inFlight = false;
    state = HistoryState(filters: filters, loading: true);
    await loadMore();
  }

  Future<void> refresh() => applyFilters(state.filters);
}

final historyControllerProvider = NotifierProvider<HistoryController, HistoryState>(
  HistoryController.new,
);
