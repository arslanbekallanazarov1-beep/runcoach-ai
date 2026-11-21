import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:runcoach_ai/screens/maps_screen.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:runcoach_ai/widgets/elevation_profile_card.dart';

void main() {
  testWidgets('switches between Kazakhstan megacities and renders elevation chart',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = WorkoutHistoryService(storage: MemoryWorkoutStorage());
    await service.load();

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MapsScreen(workoutHistory: service),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Default city: Almaty
    expect(find.byKey(const ValueKey('city-chip-almaty')), findsOneWidget);
    expect(find.byKey(const ValueKey('city-chip-astana')), findsOneWidget);
    expect(find.byKey(const ValueKey('city-chip-shymkent')), findsOneWidget);
    expect(find.text('Medeu → Dam'), findsWidgets);
    expect(find.byType(ElevationProfileChart), findsOneWidget);

    // Switch to Astana
    await tester.tap(find.byKey(const ValueKey('city-chip-astana')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Triathlon Park'), findsWidgets);

    // Switch to Shymkent
    await tester.tap(find.byKey(const ValueKey('city-chip-shymkent')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Dendropark'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });
}
