import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

  testWidgets('profile renders gear list, active shoe badge, and alerts when shoe >= 700km', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final gearService = GearTrackerService(storage: MemoryGearStorage());
    await gearService.load();
    await gearService.addShoe(name: 'Pegasus 40', startingKilometers: 720);
    await gearService.addShoe(name: 'Endorphin Speed', startingKilometers: 150);

    final authService = AuthService(
      client: MockClient((request) async {
        return http.Response('{"max_hr":190,"age":30,"zones":[]}', 200);
      }),
      baseUrl: 'http://localhost:8000',
    );

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ProfileScreen(
          user: const AuthUser(
            id: 'u1',
            email: 'runner@example.com',
            firstName: 'Alex',
            lastName: 'Runner',
          ),
          authService: authService,
          gearTracker: gearService,
          workoutHistory: WorkoutHistoryService(storage: MemoryWorkoutStorage()),
          onUserUpdated: (_) {},
          languageCode: 'en',
          onLocaleChanged: (_) {},
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your Gear'), findsOneWidget);
    expect(find.text('Pegasus 40'), findsOneWidget);
    expect(find.text('Endorphin Speed'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Time to replace shoes'), findsOneWidget);

    final speedShoe = gearService.shoes.firstWhere((s) => s.name == 'Endorphin Speed');
    await tester.tap(find.byKey(ValueKey('delete-shoe-${speedShoe.id}')));
    await tester.pumpAndSettle();

    expect(find.text('Endorphin Speed'), findsNothing);
    authService.close();
  });
}
