/// API models. Decimals arrive as strings (ADR-0011) and are kept as strings
/// for display; [num] parsing happens only where a chart needs numbers.
class Exercise {
  const Exercise({required this.name, required this.sets, required this.reps, this.weightKg});

  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise(
    name: json['name'] as String,
    sets: json['sets'] as int,
    reps: json['reps'] as int,
    weightKg: json['weight_kg'] as String?,
  );

  final String name;
  final int sets;
  final int reps;
  final String? weightKg;

  Map<String, dynamic> toJson() => {
    'name': name,
    'sets': sets,
    'reps': reps,
    if (weightKg != null && weightKg!.isNotEmpty) 'weight_kg': weightKg,
  };
}

enum WorkoutType {
  strength('Fuerza'),
  cardio('Cardio'),
  hiit('HIIT'),
  mobility('Movilidad'),
  other('Otro');

  const WorkoutType(this.label);
  final String label;

  static WorkoutType parse(String value) =>
      WorkoutType.values.firstWhere((t) => t.name == value, orElse: () => WorkoutType.other);
}

class Workout {
  const Workout({
    required this.id,
    required this.type,
    required this.performedAt,
    required this.durationMinutes,
    required this.notes,
    required this.exercises,
  });

  factory Workout.fromJson(Map<String, dynamic> json) => Workout(
    id: json['id'] as int,
    type: WorkoutType.parse(json['workout_type'] as String),
    performedAt: DateTime.parse(json['performed_at'] as String).toLocal(),
    durationMinutes: json['duration_minutes'] as int,
    notes: (json['notes'] as String?) ?? '',
    exercises: [
      for (final e in json['exercises'] as List) Exercise.fromJson(e as Map<String, dynamic>),
    ],
  );

  final int id;
  final WorkoutType type;
  final DateTime performedAt;
  final int durationMinutes;
  final String notes;
  final List<Exercise> exercises;
}

class WorkoutDraft {
  const WorkoutDraft({
    required this.type,
    required this.performedAt,
    required this.durationMinutes,
    required this.notes,
    required this.exercises,
  });

  final WorkoutType type;
  final DateTime performedAt;
  final int durationMinutes;
  final String notes;
  final List<Exercise> exercises;

  Map<String, dynamic> toJson() => {
    'workout_type': type.name,
    'performed_at': performedAt.toUtc().toIso8601String(),
    'duration_minutes': durationMinutes,
    'notes': notes,
    'exercises': [for (final e in exercises) e.toJson()],
  };
}

class WorkoutPage {
  const WorkoutPage({required this.items, required this.nextCursor});

  /// DRF returns `next` as an absolute URL built from the Host header. Only the
  /// opaque cursor is kept, so pagination works behind any proxy or port.
  factory WorkoutPage.fromJson(Map<String, dynamic> json) {
    final next = json['next'] as String?;
    return WorkoutPage(
      items: [for (final w in json['results'] as List) Workout.fromJson(w as Map<String, dynamic>)],
      nextCursor: next == null ? null : Uri.parse(next).queryParameters['cursor'],
    );
  }

  final List<Workout> items;
  final String? nextCursor;
}
