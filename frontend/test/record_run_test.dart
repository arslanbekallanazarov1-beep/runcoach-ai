import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:runcoach_ai/screens/record_run_screen.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Position _pos(double lat, double lng) => Position(
      longitude: lng,
      latitude: lat,
      timestamp: DateTime(2026, 11, 21),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 3,
      speedAccuracy: 1,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('records a live GPS run on button press without fake distance', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = WorkoutHistoryService(storage: MemoryWorkoutStorage());
    await service.load();
    final controller = StreamController<Position>();
    addTearDown(controller.close);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RecordRunScreen(
          workoutHistory: service,
          locationStreamProvider: controller.stream,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('gps-start-button')));
    await tester.pump();

    // Emit ~111m north (0.001 deg latitude)
    controller.add(_pos(43.2380, 76.8890));
    await tester.pump(const Duration(seconds: 2));
    controller.add(_pos(43.2390, 76.8890));
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.byKey(const ValueKey('gps-pause-button')));
    await tester.pump();
    expect(find.byKey(const ValueKey('gps-resume-button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('gps-finish-button')));
    await tester.pumpAndSettle();

    expect(service.workouts, hasLength(1));
    expect(service.workouts.single.distanceKm, closeTo(0.111, 0.02));
    expect(service.workouts.single.timeSeconds, greaterThanOrEqualTo(4));
    expect(find.text('Run saved on this device.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });

  testWidgets('does not invent fake distance when finishing with 0 GPS movement',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = WorkoutHistoryService(storage: MemoryWorkoutStorage());
    await service.load();
    final controller = StreamController<Position>();
    addTearDown(controller.close);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RecordRunScreen(
          workoutHistory: service,
          locationStreamProvider: controller.stream,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('gps-start-button')));
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byKey(const ValueKey('gps-finish-button')));
    await tester.pumpAndSettle();

    expect(service.workouts, isEmpty);
    expect(find.textContaining('No GPS distance recorded'), findsOneWidget);

    // One-tap switch to Manual mode preserves elapsed workout time.
    await tester.tap(find.byKey(const ValueKey('gps-switch-to-manual-button')));
    await tester.pumpAndSettle();
    final durationField = tester.widget<TextFormField>(
      find.byKey(const ValueKey('record-duration-input')),
    );
    expect(durationField.controller?.text, isNotEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });

  testWidgets('stops cleanly on immediate GPS stream error and offers manual mode',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = WorkoutHistoryService(storage: MemoryWorkoutStorage());
    await service.load();
    final controller = StreamController<Position>();
    addTearDown(controller.close);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RecordRunScreen(
          workoutHistory: service,
          locationStreamProvider: controller.stream,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('gps-start-button')));
    await tester.pump();
    controller.addError(const LocationServiceDisabledException());
    await tester.pumpAndSettle();

    // Session stopped cleanly back to idle (Start Run shown, no Finish trap).
    expect(find.byKey(const ValueKey('gps-start-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('gps-finish-button')), findsNothing);
    expect(find.textContaining('Location services are disabled'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('gps-switch-to-manual-button')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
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

    await tester.tap(find.byKey(const ValueKey('record-mode-manual')));
    await tester.pumpAndSettle();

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

    await tester.tap(find.byKey(const ValueKey('record-mode-manual')));
    await tester.pumpAndSettle();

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

  testWidgets('accepts hh:mm:ss duration and shows unit/format hints', (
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

    await tester.tap(find.byKey(const ValueKey('record-mode-manual')));
    await tester.pumpAndSettle();

    expect(find.text('Format mm:ss or hh:mm:ss'), findsOneWidget);
    expect(find.text('In kilometers (km)'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('record-distance-input')),
      '12.5',
    );
    await tester.enterText(
      find.byKey(const ValueKey('record-duration-input')),
      '1:05:30',
    );
    await tester.enterText(
      find.byKey(const ValueKey('record-heart-rate-input')),
      '148',
    );
    await tester.tap(find.byKey(const ValueKey('save-run-button')));
    await tester.pumpAndSettle();

    expect(service.workouts, hasLength(1));
    expect(service.workouts.single.timeSeconds, 3930);
    expect(service.workouts.single.averageHeartRate, 148);
    expect(find.text('12.50 km · 1:05:30'), findsOneWidget);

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
