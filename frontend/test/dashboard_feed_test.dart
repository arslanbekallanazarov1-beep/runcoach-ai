import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:runcoach_ai/models/auth_user.dart';
import 'package:runcoach_ai/screens/dashboard_screen.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';

void main() {
  testWidgets('dashboard excludes prototype social and AI chat content', (
    tester,
  ) async {
    final workoutHistory = WorkoutHistoryService(
      storage: MemoryWorkoutStorage(),
    );
    await workoutHistory.load();

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: DashboardScreen(
          languageCode: 'en',
          workoutHistory: workoutHistory,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Friend activity'), findsNothing);
    expect(find.byKey(const ValueKey('add-friend-button')), findsNothing);
    expect(find.text('Chat with AI Coach'), findsNothing);
    expect(find.text('AI Coach Insights'), findsNothing);
    expect(find.textContaining('Almaty 14°C'), findsNothing);
    expect(find.textContaining('Easy run 40 min'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    workoutHistory.dispose();
  });

  testWidgets('computes real HR zone percentages with unified zone names', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final workoutHistory = WorkoutHistoryService(
      storage: MemoryWorkoutStorage(),
    );
    await workoutHistory.load();
    await workoutHistory.addWorkout(
      distanceKm: 5,
      timeSeconds: 1800,
      averageHeartRate: 150, // 75% of 200 -> Z3 Moderate
    );

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: DashboardScreen(
          languageCode: 'en',
          workoutHistory: workoutHistory,
          user: const AuthUser(
            id: 'u1',
            email: 'a@b.c',
            firstName: 'A',
            lastName: 'B',
            maxHr: 200,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Very Light'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Moderate'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('Maximum'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('0%'), findsNWidgets(4));

    await tester.pumpWidget(const SizedBox.shrink());
    workoutHistory.dispose();
  });

  testWidgets('renders without layout overflow on narrow 360dp phone screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final workoutHistory = WorkoutHistoryService(
      storage: MemoryWorkoutStorage(),
    );
    await workoutHistory.load();
    await workoutHistory.addWorkout(
      distanceKm: 12.34,
      timeSeconds: 3900,
      averageHeartRate: 152,
      elevationGainMeters: 145,
    );

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: DashboardScreen(
          languageCode: 'en',
          workoutHistory: workoutHistory,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dashboard-kz-routes')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    workoutHistory.dispose();
  });
}
