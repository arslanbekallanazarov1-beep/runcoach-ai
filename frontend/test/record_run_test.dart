import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:runcoach_ai/screens/record_run_screen.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('RecordRunScreen cycles through start, pause, resume, and finish', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final workoutHistory = WorkoutHistoryService(storage: MemoryWorkoutStorage());
    await workoutHistory.load();

    final locationStream = StreamController<Position>.broadcast();
    addTearDown(locationStream.close);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RecordRunScreen(
          workoutHistory: workoutHistory,
          locationProvider: locationStream.stream,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('record-timer')), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
    expect(find.byKey(const ValueKey('start-run-button')), findsOneWidget);

    // Tap start
    await tester.tap(find.byKey(const ValueKey('start-run-button')));
    await tester.pump();

    final state = tester.state<RecordRunScreenState>(find.byType(RecordRunScreen));
    expect(state.runState, RunState.running);
    expect(find.byKey(const ValueKey('pause-run-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('finish-run-button')), findsOneWidget);

    // Advance timer 3 seconds
    await tester.pump(const Duration(seconds: 3));
    expect(state.elapsedSeconds, greaterThanOrEqualTo(3));

    // Tap pause
    await tester.tap(find.byKey(const ValueKey('pause-run-button')));
    await tester.pump();
    expect(state.runState, RunState.paused);
    expect(find.byKey(const ValueKey('resume-run-button')), findsOneWidget);

    // Tap resume
    await tester.tap(find.byKey(const ValueKey('resume-run-button')));
    await tester.pump();
    expect(state.runState, RunState.running);

    // Tap finish
    await tester.tap(find.byKey(const ValueKey('finish-run-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(state.runState, RunState.finished);
    expect(workoutHistory.workouts, hasLength(1));
    expect(find.byKey(const ValueKey('new-run-button')), findsOneWidget);

    // Reset for a new run
    await tester.tap(find.byKey(const ValueKey('new-run-button')));
    await tester.pump();
    expect(state.runState, RunState.idle);
    expect(find.byKey(const ValueKey('start-run-button')), findsOneWidget);
  });
}
