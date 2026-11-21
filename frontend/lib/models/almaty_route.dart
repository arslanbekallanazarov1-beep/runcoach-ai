import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Major Kazakhstan megacities supported in the curated routes catalog.
enum KzCity {
  almaty,
  astana,
  shymkent;

  String localizedName(bool isRussian) => switch (this) {
        KzCity.almaty => isRussian ? 'Алматы' : 'Almaty',
        KzCity.astana => isRussian ? 'Астана' : 'Astana',
        KzCity.shymkent => isRussian ? 'Шымкент' : 'Shymkent',
      };
}

/// A curated running route in Kazakhstan shown on the maps screen.
class AlmatyRoute {
  const AlmatyRoute({
    required this.id,
    required this.city,
    required this.nameRu,
    required this.nameEn,
    required this.descriptionRu,
    required this.descriptionEn,
    required this.color,
    required this.start,
    required this.finish,
    required this.elevationGainMeters,
    required this.distanceKm,
    required this.estimatedMinutes,
    required this.elevationProfile,
    required this.canvasPoints,
  });

  final String id;
  final KzCity city;
  final String nameRu;
  final String nameEn;
  final String descriptionRu;
  final String descriptionEn;
  final Color color;
  final LatLng start;
  final LatLng finish;
  final int elevationGainMeters;
  final double distanceKm;
  final int estimatedMinutes;
  final List<double> elevationProfile;

  /// Normalized (0..1) x/y points rendered on the route canvas.
  final List<Offset> canvasPoints;

  List<LatLng> get points => <LatLng>[start, finish];

  String localizedName(bool isRussian) => isRussian ? nameRu : nameEn;

  String localizedDescription(bool isRussian) =>
      isRussian ? descriptionRu : descriptionEn;
}

/// Curated running routes across Kazakhstan's megacities (Almaty, Astana, Shymkent).
const List<AlmatyRoute> kzRoutes = <AlmatyRoute>[
  // ── Almaty ────────────────────────────────────────────────────────────────
  AlmatyRoute(
    id: 'almaty-medeu',
    city: KzCity.almaty,
    nameRu: 'Медеу → Плотина',
    nameEn: 'Medeu → Dam',
    descriptionRu: 'Горный подъём от катка Медеу к плотине с набором высоты',
    descriptionEn: 'Mountain climb from Medeu rink toward the dam',
    color: Color(0xFFFC4C02),
    start: LatLng(43.1574, 77.0590),
    finish: LatLng(43.1440, 77.0680),
    elevationGainMeters: 340,
    distanceKm: 9.2,
    estimatedMinutes: 54,
    elevationProfile: <double>[
      0.0, 0.14, 0.30, 0.48, 0.65, 0.84, 1.0, 0.78, 0.52, 0.25, 0.0,
    ],
    canvasPoints: <Offset>[
      Offset(0.20, 0.84),
      Offset(0.27, 0.76),
      Offset(0.35, 0.66),
      Offset(0.46, 0.56),
      Offset(0.58, 0.46),
      Offset(0.72, 0.36),
      Offset(0.82, 0.30),
      Offset(0.76, 0.46),
      Offset(0.62, 0.58),
      Offset(0.44, 0.70),
      Offset(0.20, 0.84),
    ],
  ),
  AlmatyRoute(
    id: 'almaty-terrenkur',
    city: KzCity.almaty,
    nameRu: 'Терренкур',
    nameEn: 'Terrenkur Trail',
    descriptionRu: 'Тенистая дорожка вдоль реки Малая Алматинка',
    descriptionEn: 'Shaded riverside running path along Malaya Almatinka',
    color: Color(0xFFFF6B35),
    start: LatLng(43.2412, 76.9560),
    finish: LatLng(43.2140, 76.9685),
    elevationGainMeters: 95,
    distanceKm: 5.1,
    estimatedMinutes: 29,
    elevationProfile: <double>[
      0.0, 0.12, 0.24, 0.38, 0.55, 0.72, 0.90, 1.0, 0.75, 0.40, 0.0,
    ],
    canvasPoints: <Offset>[
      Offset(0.24, 0.78),
      Offset(0.32, 0.68),
      Offset(0.42, 0.60),
      Offset(0.52, 0.52),
      Offset(0.63, 0.45),
      Offset(0.74, 0.38),
      Offset(0.80, 0.32),
    ],
  ),
  AlmatyRoute(
    id: 'almaty-botanical',
    city: KzCity.almaty,
    nameRu: 'Ботанический сад',
    nameEn: 'Botanical Garden',
    descriptionRu: 'Ровный круговой маршрут для восстановительного бега',
    descriptionEn: 'Flat loop ideal for easy recovery runs',
    color: Color(0xFFFF8B3D),
    start: LatLng(43.2185, 76.9145),
    finish: LatLng(43.2185, 76.9145),
    elevationGainMeters: 25,
    distanceKm: 3.1,
    estimatedMinutes: 18,
    elevationProfile: <double>[
      0.1, 0.25, 0.4, 0.55, 0.7, 0.6, 0.45, 0.3, 0.2, 0.1,
    ],
    canvasPoints: <Offset>[
      Offset(0.50, 0.28),
      Offset(0.70, 0.34),
      Offset(0.80, 0.50),
      Offset(0.72, 0.68),
      Offset(0.50, 0.74),
      Offset(0.28, 0.66),
      Offset(0.22, 0.48),
      Offset(0.32, 0.34),
      Offset(0.50, 0.28),
    ],
  ),

  // ── Astana ────────────────────────────────────────────────────────────────
  AlmatyRoute(
    id: 'astana-triathlon',
    city: KzCity.astana,
    nameRu: 'Триатлон-парк',
    nameEn: 'Triathlon Park',
    descriptionRu: 'Профессиональная беговая трасса с ровным покрытием',
    descriptionEn: 'Dedicated flat running loop in Astana Triathlon Park',
    color: Color(0xFFFC4C02),
    start: LatLng(51.1422, 71.4545),
    finish: LatLng(51.1422, 71.4545),
    elevationGainMeters: 12,
    distanceKm: 5.0,
    estimatedMinutes: 27,
    elevationProfile: <double>[
      0.15, 0.22, 0.30, 0.25, 0.35, 0.40, 0.28, 0.20, 0.15,
    ],
    canvasPoints: <Offset>[
      Offset(0.22, 0.64),
      Offset(0.32, 0.42),
      Offset(0.52, 0.30),
      Offset(0.74, 0.36),
      Offset(0.82, 0.54),
      Offset(0.70, 0.72),
      Offset(0.46, 0.74),
      Offset(0.22, 0.64),
    ],
  ),
  AlmatyRoute(
    id: 'astana-botanical',
    city: KzCity.astana,
    nameRu: 'Ботанический сад',
    nameEn: 'Botanical Garden',
    descriptionRu: 'Широкие аллеи для темповых и интервальных тренировок',
    descriptionEn: 'Wide park avenues for tempo and interval workouts',
    color: Color(0xFFFF6B35),
    start: LatLng(51.1060, 71.4160),
    finish: LatLng(51.1060, 71.4160),
    elevationGainMeters: 8,
    distanceKm: 4.2,
    estimatedMinutes: 23,
    elevationProfile: <double>[
      0.2, 0.25, 0.22, 0.30, 0.28, 0.24, 0.20,
    ],
    canvasPoints: <Offset>[
      Offset(0.26, 0.32),
      Offset(0.74, 0.32),
      Offset(0.78, 0.52),
      Offset(0.74, 0.70),
      Offset(0.26, 0.70),
      Offset(0.22, 0.52),
      Offset(0.26, 0.32),
    ],
  ),
  AlmatyRoute(
    id: 'astana-yesil',
    city: KzCity.astana,
    nameRu: 'Набережная Есиля',
    nameEn: 'Yesil Embankment',
    descriptionRu: 'Живописный маршрут вдоль реки Есиль для длинных пробежек',
    descriptionEn: 'Scenic riverside route along the Yesil River for long runs',
    color: Color(0xFFFF8B3D),
    start: LatLng(51.1580, 71.4250),
    finish: LatLng(51.1350, 71.4600),
    elevationGainMeters: 18,
    distanceKm: 7.5,
    estimatedMinutes: 42,
    elevationProfile: <double>[
      0.1, 0.18, 0.25, 0.32, 0.28, 0.35, 0.22, 0.15, 0.1,
    ],
    canvasPoints: <Offset>[
      Offset(0.16, 0.70),
      Offset(0.28, 0.62),
      Offset(0.42, 0.54),
      Offset(0.56, 0.48),
      Offset(0.68, 0.44),
      Offset(0.84, 0.36),
    ],
  ),

  // ── Shymkent ──────────────────────────────────────────────────────────────
  AlmatyRoute(
    id: 'shymkent-dendropark',
    city: KzCity.shymkent,
    nameRu: 'Дендропарк',
    nameEn: 'Dendropark',
    descriptionRu: 'Зелёный маршрут в тени деревьев с мягким рельефом',
    descriptionEn: 'Shaded green park loop with gentle rolling hills',
    color: Color(0xFFFC4C02),
    start: LatLng(42.3530, 69.6210),
    finish: LatLng(42.3530, 69.6210),
    elevationGainMeters: 42,
    distanceKm: 4.5,
    estimatedMinutes: 26,
    elevationProfile: <double>[
      0.1, 0.30, 0.55, 0.78, 1.0, 0.72, 0.45, 0.22, 0.1,
    ],
    canvasPoints: <Offset>[
      Offset(0.28, 0.72),
      Offset(0.36, 0.50),
      Offset(0.52, 0.32),
      Offset(0.72, 0.40),
      Offset(0.78, 0.62),
      Offset(0.58, 0.76),
      Offset(0.28, 0.72),
    ],
  ),
  AlmatyRoute(
    id: 'shymkent-central-park',
    city: KzCity.shymkent,
    nameRu: 'Центральный парк',
    nameEn: 'Central Park',
    descriptionRu: 'Короткий городской круг для утренней разминки',
    descriptionEn: 'Accessible city park loop for morning easy runs',
    color: Color(0xFFFF6B35),
    start: LatLng(42.3155, 69.5945),
    finish: LatLng(42.3155, 69.5945),
    elevationGainMeters: 20,
    distanceKm: 3.2,
    estimatedMinutes: 19,
    elevationProfile: <double>[
      0.15, 0.35, 0.50, 0.45, 0.30, 0.20, 0.15,
    ],
    canvasPoints: <Offset>[
      Offset(0.34, 0.36),
      Offset(0.66, 0.34),
      Offset(0.74, 0.56),
      Offset(0.60, 0.72),
      Offset(0.30, 0.66),
      Offset(0.34, 0.36),
    ],
  ),
  AlmatyRoute(
    id: 'shymkent-tulpar',
    city: KzCity.shymkent,
    nameRu: 'Озеро Тулпар',
    nameEn: 'Tulpar Lake',
    descriptionRu: 'Открытая петля вокруг озера для ровного темпового бега',
    descriptionEn: 'Open lakeside loop for steady tempo efforts',
    color: Color(0xFFFF8B3D),
    start: LatLng(42.3620, 69.6150),
    finish: LatLng(42.3620, 69.6150),
    elevationGainMeters: 28,
    distanceKm: 5.8,
    estimatedMinutes: 33,
    elevationProfile: <double>[
      0.1, 0.22, 0.40, 0.60, 0.50, 0.35, 0.20, 0.1,
    ],
    canvasPoints: <Offset>[
      Offset(0.22, 0.56),
      Offset(0.38, 0.34),
      Offset(0.64, 0.30),
      Offset(0.82, 0.48),
      Offset(0.72, 0.70),
      Offset(0.42, 0.72),
      Offset(0.22, 0.56),
    ],
  ),
];

List<AlmatyRoute> routesForCity(KzCity city) =>
    kzRoutes.where((r) => r.city == city).toList(growable: false);

/// Backwards-compatible alias for Almaty routes.
List<AlmatyRoute> get almatyRoutes => routesForCity(KzCity.almaty);
