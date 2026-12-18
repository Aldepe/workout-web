import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api_client.dart';
import '../../auth/presentation/auth_controller.dart';

/// A stats response plus whether it came from the API's cache (X-Cache header).
class Cached<T> {
  const Cached(this.data, {required this.cacheHit});
  final T data;
  final bool cacheHit;
}

class WeekStat {
  const WeekStat({
    required this.weekStart,
    required this.workouts,
    required this.minutes,
    required this.volumeKg,
  });

  factory WeekStat.fromJson(Map<String, dynamic> json) => WeekStat(
    weekStart: DateTime.parse(json['week_start'] as String),
    workouts: json['workouts'] as int,
    minutes: json['minutes'] as int,
    volumeKg: double.parse(json['volume_kg'] as String),
  );

  final DateTime weekStart;
  final int workouts;
  final int minutes;
  final double volumeKg;
}

class PersonalRecord {
  const PersonalRecord({
    required this.exercise,
    required this.weightKg,
    required this.reps,
    required this.achievedAt,
  });

  factory PersonalRecord.fromJson(Map<String, dynamic> json) => PersonalRecord(
    exercise: json['exercise'] as String,
    weightKg: json['weight_kg'] as String,
    reps: json['reps'] as int,
    achievedAt: DateTime.parse(json['achieved_at'] as String).toLocal(),
  );

  final String exercise;
  final String weightKg;
  final int reps;
  final DateTime achievedAt;
}

class ProgressPoint {
  const ProgressPoint({
    required this.performedAt,
    required this.maxWeightKg,
    required this.volumeKg,
  });

  factory ProgressPoint.fromJson(Map<String, dynamic> json) => ProgressPoint(
    performedAt: DateTime.parse(json['performed_at'] as String).toLocal(),
    maxWeightKg: double.tryParse((json['max_weight_kg'] as String?) ?? '') ?? 0,
    volumeKg: double.parse(json['volume_kg'] as String),
  );

  final DateTime performedAt;
  final double maxWeightKg;
  final double volumeKg;
}

class StatsRepository {
  StatsRepository(this._dio);

  final Dio _dio;

  Future<Cached<List<T>>> _list<T>(
    String path,
    T Function(Map<String, dynamic>) parse, {
    Map<String, dynamic>? query,
  }) async {
    final response = await _dio.get<List<dynamic>>(path, queryParameters: query);
    return Cached([
      for (final item in response.data!) parse(item as Map<String, dynamic>),
    ], cacheHit: response.headers.value('x-cache') == 'HIT');
  }

  Future<Cached<List<WeekStat>>> weekly({int weeks = 8}) =>
      _list('stats/weekly/', WeekStat.fromJson, query: {'weeks': weeks});

  Future<Cached<List<PersonalRecord>>> records() =>
      _list('stats/records/', PersonalRecord.fromJson);

  Future<Cached<List<ProgressPoint>>> progress(String exercise) =>
      _list('stats/progress/', ProgressPoint.fromJson, query: {'exercise': exercise});
}

final statsRepositoryProvider = Provider<StatsRepository>(
  (ref) => StatsRepository(ref.watch(dioProvider)),
);

// Not autoDispose: only the visible tab is mounted (troubleshooting #12), so
// data is kept between visits and refetched only when invalidated after a write.
final weeklyStatsProvider = FutureProvider<Cached<List<WeekStat>>>((ref) {
  ref.watch(currentUserProvider);
  return ref.watch(statsRepositoryProvider).weekly();
});

final recordsProvider = FutureProvider<Cached<List<PersonalRecord>>>((ref) {
  ref.watch(currentUserProvider);
  return ref.watch(statsRepositoryProvider).records();
});

final progressProvider = FutureProvider.family<Cached<List<ProgressPoint>>, String>((
  ref,
  exercise,
) {
  ref.watch(currentUserProvider);
  return ref.watch(statsRepositoryProvider).progress(exercise);
});
