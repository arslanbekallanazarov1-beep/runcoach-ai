import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:runcoach_ai/screens/record_run_screen.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('saves entered run details without invented heart rate', (
    tester,
  ) async {
    final service = WorkoutHistoryService(storage: MemoryWorkoutStorage());
    await service.load();

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RecordRunScreen(workoutHistory: service),
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey('record-distance-input')),
      '5.2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('record-duration-input')),
      '30:00',
    );
    await tester.tap(find.byKey(const ValueKey('save-run-button')));
    await tester.pumpAndSettle();

    expect(service.workouts, hasLength(1));
    expect(service.workouts.single.distanceKm, 5.2);
    expect(service.workouts.single.timeSeconds, 1800);
    expect(service.workouts.single.averageHeartRate, isNull);
    expect(find.text('Run saved on this device.'), findsOneWidget);
    expect(find.byKey(const ValueKey('new-run-button')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });

  testWidgets('does not show a saved state when local persistence fails', (
    tester,
  ) async {
    final service = WorkoutHistoryService(storage: _FailingStorage());
    await service.load();

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RecordRunScreen(workoutHistory: service),
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey('record-distance-input')),
      '5',
    );
    await tester.enterText(
      find.byKey(const ValueKey('record-duration-input')),
      '30:00',
    );
    await tester.tap(find.byKey(const ValueKey('save-run-button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not save the run'), findsOneWidget);
    expect(find.text('Run saved on this device.'), findsNothing);
    expect(service.workouts, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });
}

class _FailingStorage extends MemoryWorkoutStorage {
  @override
  Future<void> write(String value) async {
    throw Exception('Storage is unavailable.');
  }
}
