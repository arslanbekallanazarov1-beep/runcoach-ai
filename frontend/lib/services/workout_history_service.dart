import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/run_history_item.dart';
import '../models/workout_history.dart';
import 'run_analysis_service.dart';

abstract interface class WorkoutHistoryStorage {
  Future<String?> read();
  Future<void> write(String value);
}

class SharedPreferencesWorkoutStorage implements WorkoutHistoryStorage {
  SharedPreferencesWorkoutStorage({SharedPreferencesAsync? preferences})
      : _preferences = preferences ?? SharedPreferencesAsync();

  static const _storageKey = 'runcoach.workout_history.v1';
  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(_storageKey);

  @override
  Future<void> write(String value) =>
      _preferences.setString(_storageKey, value);
}

class MemoryWorkoutStorage implements WorkoutHistoryStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }
}

class WorkoutHistoryService extends ChangeNotifier {
  WorkoutHistoryService({
    WorkoutHistoryStorage? storage,
    RunAnalysisService? historyApi,
    String language = 'en',
  })  : _storage = storage ?? SharedPreferencesWorkoutStorage(),
        _historyApi = historyApi,
        _language = language;

  final WorkoutHistoryStorage _storage;
  RunAnalysisService? _historyApi;
  String _language;
  List<WorkoutHistory> _workouts = const [];
  bool _isLoaded = false;
  String? _loadError;
  bool _isSyncedWithServer = false;

  List<WorkoutHistory> get workouts => List.unmodifiable(_workouts);
  bool get isLoaded => _isLoaded;
  String? get loadError => _loadError;
  bool get isSyncedWithServer => _isSyncedWithServer;

  void configureRemote({
    required RunAnalysisService historyApi,
    required String language,
  }) {
    _historyApi = historyApi;
    _language = language;
  }

  // Computed stats
  double get totalDistanceKm =>
      _workouts.fold(0, (sum, w) => sum + w.distanceKm);

  int get totalTimeSeconds =>
      _workouts.fold(0, (sum, w) => sum + w.timeSeconds);

  double get averagePaceMinPerKm {
    if (_workouts.isEmpty) return 0;
    final totalDistance = _workouts.fold(0.0, (sum, w) => sum + w.distanceKm);
    if (totalDistance == 0) return 0;
    final totalTime = _workouts.fold(0, (sum, w) => sum + w.timeSeconds);
    return (totalTime / 60.0) / totalDistance;
  }

  int get totalWorkouts => _workouts.length;

  Future<void> load() async {
    _loadError = null;
    try {
      final remoteRuns = await _fetchRemoteRuns();
      if (remoteRuns != null) {
        final localWorkouts = await _readStoredWorkouts();
        final workoutsById = {
          for (final run in remoteRuns) run.id: _workoutFromRun(run),
        };
        for (final workout in localWorkouts.where((item) => !item.isSynced)) {
          workoutsById[workout.id] = workout;
        }
        final merged = workoutsById.values.toList()
          ..sort((a, b) => b.date.compareTo(a.date));
        await _save(merged, notify: false);
        _isSyncedWithServer = true;
        return;
      }

      final parsed = await _readStoredWorkouts();
      // Filter out bad data: distance <= 0, duration <= 0, or absurd pace
      final cleaned = parsed.where((w) {
        if (w.distanceKm <= 0 || w.timeSeconds <= 0) return false;
        // Filter out absurd pace (> 60 min/km or < 2 min/km)
        if (w.paceMinPerKm > 60 || w.paceMinPerKm < 2) return false;
        return true;
      }).toList();

      if (cleaned.length != parsed.length) {
        await _save(cleaned, notify: false);
      }

      _workouts = List.unmodifiable(cleaned);
      _isSyncedWithServer = false;
    } on Exception catch (error) {
      _loadError = error.toString();
      _isSyncedWithServer = false;
    } finally {
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> addWorkout({
    required double distanceKm,
    required int timeSeconds,
    double elevationGainMeters = 0.0,
    int? averageHeartRate,
    int? rpe,
  }) async {
    if (!distanceKm.isFinite || distanceKm <= 0) {
      throw ArgumentError.value(
        distanceKm,
        'distanceKm',
        'Run distance must be greater than zero.',
      );
    }
    if (timeSeconds <= 0) {
      throw ArgumentError.value(
        timeSeconds,
        'timeSeconds',
        'Run time must be greater than zero.',
      );
    }
    if (averageHeartRate != null && averageHeartRate <= 0) {
      throw ArgumentError.value(
        averageHeartRate,
        'averageHeartRate',
        'Average heart rate must be greater than zero.',
      );
    }
    if (rpe != null && (rpe < 1 || rpe > 10)) {
      throw ArgumentError.value(rpe, 'rpe', 'RPE must be between 1 and 10.');
    }

    final historyApi = _historyApi;
    if (historyApi != null && averageHeartRate != null && rpe != null) {
      await historyApi.analyzeRun(
        distanceKm: distanceKm,
        timeSeconds: timeSeconds,
        averageHeartRate: averageHeartRate,
        rpe: rpe,
        language: _language,
      );
      await load();
      return;
    }

    final paceMinPerKm = (timeSeconds / 60.0) / distanceKm;

    final workout = WorkoutHistory(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      date: DateTime.now(),
      distanceKm: distanceKm,
      timeSeconds: timeSeconds,
      paceMinPerKm: paceMinPerKm,
      elevationGainMeters: elevationGainMeters,
      averageHeartRate: averageHeartRate,
      isSynced: false,
    );

    final updated = [workout, ..._workouts];
    await _save(updated);
    _isSyncedWithServer = false;
  }

  Future<void> removeWorkout(String id) async {
    WorkoutHistory? workout;
    for (final item in _workouts) {
      if (item.id == id) {
        workout = item;
        break;
      }
    }
    if (workout?.isSynced == true && _historyApi != null) {
      try {
        await _historyApi!.deleteRun(id);
      } on RunAnalysisException catch (error) {
        // If the run is already missing on the server (e.g. after a Render Free
        // restart/redeploy or prior deletion), still remove it locally.
        if (error.statusCode != 404 && error.statusCode != 422) {
          rethrow;
        }
      }
    }
    final updated = _workouts.where((w) => w.id != id).toList();
    if (updated.length == _workouts.length) return;
    await _save(updated);
  }

  Future<void> clearHistory() async {
    _isSyncedWithServer = false;
    await _save(const []);
  }

  Future<void> _save(
    List<WorkoutHistory> workouts, {
    bool notify = true,
  }) async {
    await _storage.write(
      jsonEncode(
        workouts.map((w) => w.toJson()).toList(growable: false),
      ),
    );
    _workouts = List.unmodifiable(workouts);
    if (notify) notifyListeners();
  }

  Future<void> clear() async {
    await _save(const []);
    _isSyncedWithServer = false;
  }

  Future<List<RunHistoryItem>?> _fetchRemoteRuns() async {
    final historyApi = _historyApi;
    if (historyApi == null) return null;
    try {
      return await historyApi.fetchRecentRuns(language: _language);
    } on RunAnalysisException catch (error) {
      _loadError = error.message;
      return null;
    }
  }

  WorkoutHistory _workoutFromRun(RunHistoryItem run) {
    return WorkoutHistory(
      id: run.id,
      date: run.date,
      distanceKm: run.distanceKm,
      timeSeconds: run.timeSeconds,
      paceMinPerKm: (run.timeSeconds / 60.0) / run.distanceKm,
      averageHeartRate: run.averageHeartRate,
      isSynced: true,
    );
  }

  Future<List<WorkoutHistory>> _readStoredWorkouts() async {
    final stored = await _storage.read();
    if (stored == null) return const [];
    final decoded = jsonDecode(stored);
    if (decoded is! List) {
      throw const FormatException('Stored workout history has invalid shape.');
    }
    return decoded.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Stored workout entry is invalid.');
      }
      return WorkoutHistory.fromJson(item);
    }).toList(growable: false);
  }
}
