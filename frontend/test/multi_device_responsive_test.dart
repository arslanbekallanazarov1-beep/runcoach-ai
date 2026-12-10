import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:runcoach_ai/main.dart';
import 'package:runcoach_ai/models/auth_user.dart';
import 'package:runcoach_ai/screens/analyze_run_screen.dart';
import 'package:runcoach_ai/screens/maps_screen.dart';
import 'package:runcoach_ai/screens/weather_screen.dart';
import 'package:runcoach_ai/services/auth_service.dart';
import 'package:runcoach_ai/services/gear_tracker_service.dart';
import 'package:runcoach_ai/services/run_analysis_service.dart';
import 'package:runcoach_ai/services/workout_history_service.dart';
import 'package:runcoach_ai/theme/elite_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _PhoneProfile {
  const _PhoneProfile(
    this.name,
    this.size, {
    this.locale = 'ru',
    this.textScale = 1.0,
  });

  final String name;
  final Size size;
  final String locale;
  final double textScale;
}

const _phoneProfiles = <_PhoneProfile>[
  _PhoneProfile('iPhone SE / Ultra-compact (320x568 RU)', Size(320, 568)),
  _PhoneProfile('Compact Android Galaxy A (360x640 RU)', Size(360, 640)),
  _PhoneProfile(
    'Compact Android 1.25x Font Scale (360x640 RU)',
    Size(360, 640),
    textScale: 1.25,
  ),
  _PhoneProfile('Pixel 8 / iPhone 15 (393x852 EN)', Size(393, 852), locale: 'en'),
  _PhoneProfile('Galaxy S24 Ultra / Pro Max (430x932 RU)', Size(430, 932)),
  _PhoneProfile('Landscape Phone (640x360 RU)', Size(640, 360)),
];

void main() {
  final mockApiClient = MockClient((request) async {
    if (request.url.path.endsWith('/runs')) {
      return http.Response(
        jsonEncode({
          'runs': [
            {
              'id': 'run-1',
              'date': DateTime.now().toIso8601String(),
              'distance_km': 6.4,
              'time_seconds': 2100,
              'pace': '5:28',
              'avg_hr': 152,
              'rpe': 5,
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return http.Response('{}', 404);
  });

  for (final profile in _phoneProfiles) {
    testWidgets(
      'AuthScreen and all 5 main tabs render without overflow on ${profile.name}',
      (tester) async {
        SharedPreferences.setMockInitialValues({'locale': profile.locale});
        await tester.binding.setSurfaceSize(profile.size);
        tester.platformDispatcher.textScaleFactorTestValue = profile.textScale;
        addTearDown(() {
          tester.binding.setSurfaceSize(null);
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        // 1. Unauthenticated launch (AuthScreen)
        final unauthService = AuthService(
          client: mockApiClient,
          tokenStorage: MemoryAuthTokenStorage(),
        );
        await tester.pumpWidget(
          RunCoachApp(
            authService: unauthService,
            gearTracker: GearTrackerService(storage: MemoryGearStorage()),
            workoutHistory: WorkoutHistoryService(
              storage: MemoryWorkoutStorage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 2. Authenticated launch across all 5 tabs in IndexedStack
        final workoutHistory = WorkoutHistoryService(
          storage: MemoryWorkoutStorage(),
        );
        final gearTracker = GearTrackerService(storage: MemoryGearStorage());
        await gearTracker.load();
        await gearTracker.addShoe(
          name: 'Nike Pegasus 41 Gore-Tex Winter Edition',
          startingKilometers: 725,
        );
        await tester.pumpWidget(
          RunCoachApp(
            key: UniqueKey(),
            service: RunAnalysisService(client: mockApiClient),
            authService: AuthService(
              client: mockApiClient,
              tokenStorage: MemoryAuthTokenStorage(),
            ),
            initialUser: const AuthUser(
              id: 'device-user-1',
              email: 'arsen.runner@example.com',
              firstName: 'Арсен',
              lastName: 'Алланазаров',
              goal: 'Полумарафон за 1:45',
              experienceLevel: 'intermediate',
              weeklyMileageKm: 32.5,
              maxHr: 192,
              age: 26,
              availableTrainingDays: ['mon', 'wed', 'fri', 'sun'],
            ),
            gearTracker: gearTracker,
            workoutHistory: workoutHistory,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(tester.takeException(), isNull);

        for (final tabKey in const [
          'tab-dashboard',
          'tab-plan',
          'tab-record',
          'tab-history',
          'tab-profile',
        ]) {
          await tester.tap(find.byKey(ValueKey(tabKey)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 80));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Tab $tabKey overflowed or threw on ${profile.name}',
          );
          if (tabKey == 'tab-record') {
            await tester.ensureVisible(
              find.byKey(const ValueKey('record-mode-manual')),
            );
            await tester.tap(find.byKey(const ValueKey('record-mode-manual')));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'RecordRun manual mode overflowed on ${profile.name}',
            );
          }
        }

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'Secondary screens (Maps, AnalyzeRun, Weather) render without overflow on ${profile.name}',
      (tester) async {
        await tester.binding.setSurfaceSize(profile.size);
        tester.platformDispatcher.textScaleFactorTestValue = profile.textScale;
        addTearDown(() {
          tester.binding.setSurfaceSize(null);
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final workoutHistory = WorkoutHistoryService(
          storage: MemoryWorkoutStorage(),
        );
        await workoutHistory.load();

        Widget wrap(Widget child) {
          return MaterialApp(
            theme: EliteTheme.dark,
            locale: Locale(profile.locale),
            supportedLocales: const [Locale('en'), Locale('ru')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: child,
          );
        }

        // MapsScreen (with Start Run button active!)
        await tester.pumpWidget(
          wrap(
            MapsScreen(
              workoutHistory: workoutHistory,
              onStartRun: () {},
              tileProvider: _MemoryTileProvider(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'MapsScreen overflowed on ${profile.name}',
        );

        // AnalyzeRunScreen
        await tester.pumpWidget(
          wrap(AnalyzeRunScreen(languageCode: profile.locale)),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'AnalyzeRunScreen overflowed on ${profile.name}',
        );

        // WeatherScreen
        await tester.pumpWidget(
          wrap(WeatherScreen(languageCode: profile.locale)),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'WeatherScreen overflowed on ${profile.name}',
        );

        await tester.pumpWidget(const SizedBox.shrink());
        workoutHistory.dispose();
      },
    );
  }
}
