import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:runcoach_ai/models/auth_user.dart';
import 'package:runcoach_ai/screens/profile_screen.dart';
import 'package:runcoach_ai/services/auth_service.dart';
import 'package:runcoach_ai/services/gear_tracker_service.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('edits max HR and age and displays calculated zones', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final requests = <http.Request>[];
    final service = AuthService(
      client: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'max_hr': 190,
              'age': 36,
              'zones': [
                {'zone': 'Z1 Very Light', 'min_bpm': 95, 'max_bpm': 114},
                {'zone': 'Z2 Light', 'min_bpm': 114, 'max_bpm': 133},
                {'zone': 'Z3 Moderate', 'min_bpm': 133, 'max_bpm': 152},
                {'zone': 'Z4 Hard', 'min_bpm': 152, 'max_bpm': 171},
                {'zone': 'Z5 Maximum', 'min_bpm': 171, 'max_bpm': 190},
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'runner-1',
              'email': 'runner@example.com',
              'first_name': 'Alex',
              'last_name': 'Runner',
              'max_hr': 190,
              'age': 36,
            },
          }),
          200,
        );
      }),
      baseUrl: 'http://localhost:8000',
    );
    AuthUser? updatedUser;
    var profileUser = const AuthUser(
      id: 'runner-1',
      email: 'runner@example.com',
      firstName: 'Alex',
      lastName: 'Runner',
      maxHr: 180,
      age: 35,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => ProfileScreen(
            user: profileUser,
            authService: service,
            workoutHistory: WorkoutHistoryService(storage: MemoryWorkoutStorage()),
            onUserUpdated: (user) {
              updatedUser = user;
              setState(() => profileUser = user);
            },
            languageCode: 'en',
            onLocaleChanged: (_) {},
            onLogout: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Heart rate zones'), findsOneWidget);
    expect(find.text('Z5 Maximum'), findsOneWidget);
    expect(find.text('Range 171-190 bpm'), findsOneWidget);

    final emailEditable = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('profile-email')),
        matching: find.byType(EditableText),
      ),
    );
    expect(emailEditable.readOnly, isTrue);

    await tester.enterText(find.byKey(const ValueKey('profile-max-hr')), '190');
    await tester.enterText(find.byKey(const ValueKey('profile-age')), '36');
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    final profileUpdate = requests.singleWhere(
      (request) => request.method == 'PATCH',
    );
    expect(profileUpdate.url.path, '/api/v1/profile');
    expect(jsonDecode(profileUpdate.body), {'max_hr': 190, 'age': 36});
    expect(updatedUser?.maxHr, 190);
    expect(updatedUser?.age, 36);
    await tester.pumpAndSettle();
    expect(find.text('190 BPM'), findsOneWidget);
    expect(find.text('Range 171-190 bpm'), findsOneWidget);
    expect(tester.takeException(), isNull);
    service.close();
  });

  testWidgets('delete account button shows confirmation dialog', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = AuthService(
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({'zones': []}),
            200,
          );
        }
        // DELETE /api/v1/profile
        if (request.method == 'DELETE') {
          return http.Response('{}', 200);
        }
        return http.Response('{}', 200);
      }),
      baseUrl: 'http://localhost:8000',
    );

    var loggedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => ProfileScreen(
            user: const AuthUser(
              id: 'test-user',
              email: 'test@example.com',
              firstName: 'Test',
              lastName: 'Runner',
            ),
            authService: service,
            workoutHistory: WorkoutHistoryService(storage: MemoryWorkoutStorage()),
            onUserUpdated: (_) {},
            languageCode: 'en',
            onLocaleChanged: (_) {},
            onLogout: () async => loggedOut = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The delete account button must be present
    expect(find.byKey(const ValueKey('delete-account-button')), findsOneWidget);

    // Tap delete account button — confirmation dialog should appear
    await tester.tap(find.byKey(const ValueKey('delete-account-button')));
    await tester.pumpAndSettle();

    expect(find.text('Delete account'), findsWidgets);
    expect(find.text('Cancel'), findsOneWidget);

    // Cancel should dismiss without logging out
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(loggedOut, isFalse);

    service.close();
  });

  testWidgets(
      'confirming account deletion clears local data and exits without logout prompt',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    var deleteCalled = false;
    final service = AuthService(
      client: MockClient((request) async {
        if (request.method == 'DELETE' &&
            request.url.path == '/api/v1/profile') {
          deleteCalled = true;
          return http.Response('{"status":"deleted"}', 200);
        }
        return http.Response(jsonEncode({'zones': []}), 200);
      }),
      baseUrl: 'http://localhost:8000',
    );

    final workoutStorage = MemoryWorkoutStorage();
    final workoutHistory = WorkoutHistoryService(storage: workoutStorage);
    await workoutHistory.load();
    await workoutHistory.addWorkout(distanceKm: 5, timeSeconds: 1800);

    final gearStorage = MemoryGearStorage();
    final gearTracker = GearTrackerService(storage: gearStorage);
    await gearTracker.load();
    await gearTracker.addShoe(name: 'Pegasus 41', startingKilometers: 50);

    var logoutPromptCalled = false;
    var accountDeletedCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileScreen(
          user: const AuthUser(
            id: 'test-user',
            email: 'test@example.com',
            firstName: 'Test',
            lastName: 'Runner',
          ),
          authService: service,
          workoutHistory: workoutHistory,
          gearTracker: gearTracker,
          onUserUpdated: (_) {},
          languageCode: 'en',
          onLocaleChanged: (_) {},
          onLogout: () async => logoutPromptCalled = true,
          onAccountDeleted: () async => accountDeletedCalled = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('delete-account-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete account'));
    await tester.pumpAndSettle();

    expect(deleteCalled, isTrue);
    expect(accountDeletedCalled, isTrue);
    expect(logoutPromptCalled, isFalse);
    expect(workoutHistory.workouts, isEmpty);
    expect(workoutStorage.value, '[]');
    expect(gearTracker.shoes, isEmpty);
    expect(tester.takeException(), isNull);

    service.close();
    workoutHistory.dispose();
    gearTracker.dispose();
  });
}
