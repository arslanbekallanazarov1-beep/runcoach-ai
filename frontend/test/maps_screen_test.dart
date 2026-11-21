import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:runcoach_ai/screens/maps_screen.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:runcoach_ai/widgets/elevation_profile_card.dart';

// 1x1 transparent PNG for offline TileLayer rendering in widget tests.
final _transparentTile = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _MemoryTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_transparentTile);
}

void main() {
  testWidgets(
      'renders interactive FlutterMap with KZ megacities and elevation chart',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = WorkoutHistoryService(storage: MemoryWorkoutStorage());
    await service.load();

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: MapsScreen(
          workoutHistory: service,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byKey(const ValueKey('city-chip-almaty')), findsOneWidget);
    expect(find.byKey(const ValueKey('city-chip-astana')), findsOneWidget);
    expect(find.byKey(const ValueKey('city-chip-shymkent')), findsOneWidget);
    expect(find.text('Medeu → Dam'), findsWidgets);
    expect(find.byType(ElevationProfileChart), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('city-chip-astana')));
    await tester.pumpAndSettle();
    expect(find.text('Triathlon Park'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('city-chip-shymkent')));
    await tester.pumpAndSettle();
    expect(find.text('Dendropark'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    service.dispose();
  });
}
