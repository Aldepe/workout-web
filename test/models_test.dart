import 'package:flutter_test/flutter_test.dart';
import 'package:workout_web/features/workouts/data/models.dart';

void main() {
  test('WorkoutPage keeps only the opaque cursor from DRF next URL', () {
    final page = WorkoutPage.fromJson({
      'next': 'http://localhost/api/workouts/?cursor=cD0yMDI2&page_size=20',
      'previous': null,
      'results': <dynamic>[],
    });

    expect(page.nextCursor, 'cD0yMDI2');
  });

  test('last page has no cursor', () {
    final page = WorkoutPage.fromJson({'next': null, 'previous': null, 'results': <dynamic>[]});

    expect(page.nextCursor, isNull);
  });

  test('Workout parses decimals as strings (ADR-0011)', () {
    final workout = Workout.fromJson({
      'id': 1,
      'workout_type': 'strength',
      'performed_at': '2026-12-10T18:00:00Z',
      'duration_minutes': 50,
      'notes': '',
      'exercises': [
        {'name': 'Sentadilla', 'sets': 4, 'reps': 8, 'weight_kg': '100.00'},
      ],
    });

    expect(workout.type, WorkoutType.strength);
    expect(workout.exercises.single.weightKg, '100.00');
  });

  test('WorkoutDraft omits empty weight and sends UTC timestamps', () {
    final json = WorkoutDraft(
      type: WorkoutType.cardio,
      performedAt: DateTime.utc(2026, 12, 10, 18),
      durationMinutes: 30,
      notes: '',
      exercises: const [Exercise(name: 'Remo', sets: 3, reps: 10, weightKg: '')],
    ).toJson();

    expect(json['performed_at'], '2026-12-10T18:00:00.000Z');
    expect((json['exercises'] as List).single, isNot(contains('weight_kg')));
  });
}
