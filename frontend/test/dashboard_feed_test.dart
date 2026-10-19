import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:runcoach_ai/screens/dashboard_screen.dart';
import 'package:runcoach_ai/services/friend_service.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('dashboard displays social feed and toggles kudos', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final friendService = FriendService();
    final workoutHistory = WorkoutHistoryService(storage: MemoryWorkoutStorage());
    await workoutHistory.load();

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: DashboardScreen(
          languageCode: 'en',
          friendService: friendService,
          workoutHistory: workoutHistory,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Friend activity'), findsOneWidget);
    expect(find.text('Ali'), findsWidgets);
    expect(find.text('Dina'), findsWidgets);

    final initialKudos = friendService.feed.first.kudosCount;
    // Tap the kudos button on first activity
    await tester.tap(find.byKey(const ValueKey('kudos-activity-1')));
    await tester.pumpAndSettle();

    expect(friendService.feed.first.hasGivenKudos, isTrue);
    expect(friendService.feed.first.kudosCount, initialKudos + 1);

    // Untoggle
    await tester.tap(find.byKey(const ValueKey('kudos-activity-1')));
    await tester.pumpAndSettle();

    expect(friendService.feed.first.hasGivenKudos, isFalse);
    expect(friendService.feed.first.kudosCount, initialKudos);
  });
}
