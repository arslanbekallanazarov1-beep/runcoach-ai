import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:runcoach_ai/services/run_analysis_service.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';

void main() {
  test('saves runs without invented metrics and preserves local runs on sync',
      () async {
    final requests = <http.Request>[];
    final api = RunAnalysisService(
      client: MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({
            'runs': [
              {
                'id': 'server-run',
                'date': '2026-11-07T08:00:00Z',
                'distance_km': 8.0,
                'time_seconds': 3000,
                'pace': '6:15',
                'avg_hr': 160,
                'rpe': 6,
                'sleep_hours': null,
                'resting_hr': null,
                'training_load': 300,
                'intensity_zone': 'Moderate/Threshold',
                'recommendation': 'Base Aerobic Run',
                'coach_feedback': 'Steady run.',
              },
            ],
          }),
          200,
        );
      }),
      baseUrl: 'http://localhost:8000',
    );
    final storage = MemoryWorkoutStorage();
    final service = WorkoutHistoryService(storage: storage, historyApi: api);

    await service.addWorkout(distanceKm: 5, timeSeconds: 1800);

    expect(requests, isEmpty);
    expect(service.workouts, hasLength(1));
    final localWorkoutId = service.workouts.single.id;
    expect(service.workouts.single.averageHeartRate, isNull);
    expect(service.workouts.single.isSynced, isFalse);

    await service.load();

    expect(requests, hasLength(1));
    expect(requests.single.url.path, '/api/v1/runs');
    expect(
      service.workouts.map((workout) => workout.id).toSet(),
      containsAll(['server-run', localWorkoutId]),
    );
    expect(service.workouts, hasLength(2));
    expect(
      service.workouts.singleWhere((workout) => !workout.isSynced).distanceKm,
      5,
    );

    service.dispose();
    api.close();
  });
}
