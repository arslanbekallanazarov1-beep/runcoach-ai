import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:runcoach_ai/models/auth_user.dart';
import 'package:runcoach_ai/main.dart';
import 'package:runcoach_ai/services/gear_tracker_service.dart';
import 'package:runcoach_ai/services/coach_speech_service.dart';
import 'package:runcoach_ai/services/run_analysis_service.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSpeechService implements CoachSpeechService {
  @override
  Future<void> speak({
    required String text,
    required String languageCode,
  }) async {}

  @override
  Future<void> stop() async {}
}

Widget _app() {
  final client = MockClient((request) async {
    if (request.method == 'GET') {
      return http.Response('{"runs":[]}', 200);
    }
    throw http.ClientException('offline');
  });
  return RunCoachApp(
    service: RunAnalysisService(client: client),
    initialUser: const AuthUser(
      id: 'test-user',
      email: 'runner@example.com',
      firstName: 'Test',
      lastName: 'Runner',
    ),
    gearTracker: GearTrackerService(storage: MemoryGearStorage()),
    workoutHistory: WorkoutHistoryService(
      storage: MemoryWorkoutStorage(),
    ),
    speechService: _MockSpeechService(),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('switches core interface labels between English and Russian', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Training plan'), findsWidgets);
    expect(find.byKey(const ValueKey('language-toggle')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('tab-profile')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('language-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Русский'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('RU'), findsOneWidget);
    expect(find.text('Профиль'), findsWidgets);
  });

  testWidgets('switches between light and dark app themes from Profile', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const ValueKey('theme-toggle')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('tab-profile')));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Switch to dark mode'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('theme-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Switch to light mode'), findsOneWidget);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tester.tap(find.byKey(const ValueKey('theme-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Switch to dark mode'), findsOneWidget);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
  });

  testWidgets('restores saved locale and theme from SharedPreferences', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'theme_mode': ThemeMode.dark.index,
      'locale': 'ru',
    });
    await tester.pumpWidget(_app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('ru'),
    );
    expect(find.text('План тренировок'), findsWidgets);
  });
}
