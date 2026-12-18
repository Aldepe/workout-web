import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api_client.dart';
import 'models.dart';

class WorkoutFilters {
  const WorkoutFilters({this.from, this.to, this.type});

  final DateTime? from;
  final DateTime? to;
  final WorkoutType? type;

  Map<String, String> toQuery() {
    final day = DateFormat('yyyy-MM-dd');
    return {
      if (from != null) 'from': day.format(from!),
      if (to != null) 'to': day.format(to!),
      if (type != null) 'type': type!.name,
    };
  }
}

class WorkoutsRepository {
  WorkoutsRepository(this._dio);

  final Dio _dio;

  Future<WorkoutPage> page({
    String? cursor,
    WorkoutFilters filters = const WorkoutFilters(),
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      'workouts/',
      queryParameters: {...filters.toQuery(), 'cursor': ?cursor},
    );
    return WorkoutPage.fromJson(response.data!);
  }

  /// [idempotencyKey] is generated once per user intent (when the form opens)
  /// and reused on every retry of that intent (ADR-0012).
  Future<Workout> create(WorkoutDraft draft, {required String idempotencyKey}) async {
    final response = await _dio.post<Map<String, dynamic>>(
      'workouts/',
      data: draft.toJson(),
      options: Options(headers: {'Idempotency-Key': idempotencyKey}),
    );
    return Workout.fromJson(response.data!);
  }
}

final workoutsRepositoryProvider = Provider<WorkoutsRepository>(
  (ref) => WorkoutsRepository(ref.watch(dioProvider)),
);
