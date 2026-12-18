import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:workout_web/features/auth/presentation/auth_controller.dart';
import 'package:workout_web/features/workouts/data/models.dart';
import 'package:workout_web/features/workouts/data/workouts_repository.dart';
import 'package:workout_web/features/workouts/presentation/history_controller.dart';

class _FakeRepository extends Mock implements WorkoutsRepository {}

Workout _workout(int id) => Workout(
  id: id,
  type: WorkoutType.strength,
  performedAt: DateTime(2026, 12, id),
  durationMinutes: 60,
  notes: '',
  exercises: const [],
);

void main() {
  late _FakeRepository repository;
  late ProviderContainer container;

  setUpAll(() => registerFallbackValue(const WorkoutFilters()));

  setUp(() {
    repository = _FakeRepository();
    container = ProviderContainer(
      overrides: [
        workoutsRepositoryProvider.overrideWithValue(repository),
        currentUserProvider.overrideWithValue('demo@example.com'),
      ],
    );
  });

  tearDown(() => container.dispose());

  test('follows the cursor page by page until the end', () async {
    when(
      () => repository.page(cursor: null, filters: any(named: 'filters')),
    ).thenAnswer((_) async => WorkoutPage(items: [_workout(2)], nextCursor: 'c1'));
    when(
      () => repository.page(
        cursor: 'c1',
        filters: any(named: 'filters'),
      ),
    ).thenAnswer((_) async => WorkoutPage(items: [_workout(1)], nextCursor: null));

    final controller = container.read(historyControllerProvider.notifier);
    await controller.loadMore();
    await controller.loadMore();
    await controller.loadMore(); // Already at the end: no extra request.

    final state = container.read(historyControllerProvider);
    expect(state.items.map((w) => w.id), [2, 1]);
    expect(state.reachedEnd, isTrue);
    verify(() => repository.page(cursor: null, filters: any(named: 'filters'))).called(1);
  });

  test('concurrent loadMore calls issue a single request', () async {
    when(
      () => repository.page(cursor: null, filters: any(named: 'filters')),
    ).thenAnswer((_) async => WorkoutPage(items: [_workout(1)], nextCursor: null));

    final controller = container.read(historyControllerProvider.notifier);
    await Future.wait([controller.loadMore(), controller.loadMore(), controller.loadMore()]);

    verify(() => repository.page(cursor: null, filters: any(named: 'filters'))).called(1);
  });
}
