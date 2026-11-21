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

/// A curated running route in Kazakhstan shown on the interactive street map.
class AlmatyRoute {
  const AlmatyRoute({
    required this.id,
    required this.city,
    required this.nameRu,
    required this.nameEn,
    required this.descriptionRu,
    required this.descriptionEn,
    required this.color,
    required this.waypoints,
    required this.elevationGainMeters,
    required this.distanceKm,
    required this.estimatedMinutes,
    required this.elevationProfile,
  });

  final String id;
  final KzCity city;
  final String nameRu;
  final String nameEn;
  final String descriptionRu;
  final String descriptionEn;
  final Color color;

  /// Real GPS coordinates along streets/parks rendered on OpenStreetMap.
  final List<LatLng> waypoints;
  final int elevationGainMeters;
  final double distanceKm;
  final int estimatedMinutes;
  final List<double> elevationProfile;

  LatLng get start => waypoints.first;
  LatLng get finish => waypoints.last;
  List<LatLng> get points => waypoints;

  LatLng get center {
    var lat = 0.0;
    var lng = 0.0;
    for (final p in waypoints) {
      lat += p.latitude;
      lng += p.longitude;
    }
    return LatLng(lat / waypoints.length, lng / waypoints.length);
  }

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
    descriptionRu: 'Горный подъём от катка Медеу к плотине по ул. Горная',
    descriptionEn: 'Mountain climb from Medeu rink toward the dam',
    color: Color(0xFFFC4C02),
    waypoints: <LatLng>[
      LatLng(43.1574, 77.0590),
      LatLng(43.1552, 77.0604),
      LatLng(43.1526, 77.0618),
      LatLng(43.1501, 77.0642),
      LatLng(43.1476, 77.0660),
      LatLng(43.1445, 77.0682),
    ],
    elevationGainMeters: 340,
    distanceKm: 9.2,
    estimatedMinutes: 54,
    elevationProfile: <double>[
      0.0, 0.14, 0.30, 0.48, 0.65, 0.84, 1.0, 0.78, 0.52, 0.25, 0.0,
    ],
  ),
  AlmatyRoute(
    id: 'almaty-terrenkur',
    city: KzCity.almaty,
    nameRu: 'Терренкур',
    nameEn: 'Terrenkur Trail',
    descriptionRu: 'Тенистая дорожка вдоль реки Малая Алматинка (пр. Достык)',
    descriptionEn: 'Shaded riverside running path along Malaya Almatinka',
    color: Color(0xFFFF6B35),
    waypoints: <LatLng>[
      LatLng(43.2412, 76.9562),
      LatLng(43.2360, 76.9585),
      LatLng(43.2308, 76.9609),
      LatLng(43.2255, 76.9636),
      LatLng(43.2202, 76.9660),
      LatLng(43.2145, 76.9688),
    ],
    elevationGainMeters: 95,
    distanceKm: 5.1,
    estimatedMinutes: 29,
    elevationProfile: <double>[
      0.0, 0.12, 0.24, 0.38, 0.55, 0.72, 0.90, 1.0, 0.75, 0.40, 0.0,
    ],
  ),
  AlmatyRoute(
    id: 'almaty-botanical',
    city: KzCity.almaty,
    nameRu: 'Ботанический сад',
    nameEn: 'Botanical Garden',
    descriptionRu: 'Ровный круговой маршрут вдоль ул. Тимирязева и Аль-Фараби',
    descriptionEn: 'Flat loop near Timiryazev & Al-Farabi avenues',
    color: Color(0xFFFF8B3D),
    waypoints: <LatLng>[
      LatLng(43.2225, 76.9120),
      LatLng(43.2228, 76.9195),
      LatLng(43.2165, 76.9205),
      LatLng(43.2152, 76.9130),
      LatLng(43.2190, 76.9108),
      LatLng(43.2225, 76.9120),
    ],
    elevationGainMeters: 25,
    distanceKm: 3.1,
    estimatedMinutes: 18,
    elevationProfile: <double>[
      0.1, 0.25, 0.4, 0.55, 0.7, 0.6, 0.45, 0.3, 0.2, 0.1,
    ],
  ),

  // ── Astana ────────────────────────────────────────────────────────────────
  AlmatyRoute(
    id: 'astana-triathlon',
    city: KzCity.astana,
    nameRu: 'Триатлон-парк',
    nameEn: 'Triathlon Park',
    descriptionRu: 'Беговая трасса вдоль набережной и пр. Бауыржана Момышулы',
    descriptionEn: 'Dedicated flat running loop in Astana Triathlon Park',
    color: Color(0xFFFC4C02),
    waypoints: <LatLng>[
      LatLng(51.1422, 71.4545),
      LatLng(51.1455, 71.4590),
      LatLng(51.1440, 71.4665),
      LatLng(51.1392, 71.4648),
      LatLng(51.1385, 71.4568),
      LatLng(51.1422, 71.4545),
    ],
    elevationGainMeters: 12,
    distanceKm: 5.0,
    estimatedMinutes: 27,
    elevationProfile: <double>[
      0.15, 0.22, 0.30, 0.25, 0.35, 0.40, 0.28, 0.20, 0.15,
    ],
  ),
  AlmatyRoute(
    id: 'astana-botanical',
    city: KzCity.astana,
    nameRu: 'Ботанический сад',
    nameEn: 'Botanical Garden',
    descriptionRu: 'Широкие аллеи между ул. Орынбор и пр. Кабанбай батыра',
    descriptionEn: 'Wide park avenues between Orynbor & Kabanbay Batyr',
    color: Color(0xFFFF6B35),
    waypoints: <LatLng>[
      LatLng(51.1088, 71.4110),
      LatLng(51.1090, 71.4215),
      LatLng(51.1032, 71.4218),
      LatLng(51.1030, 71.4112),
      LatLng(51.1088, 71.4110),
    ],
    elevationGainMeters: 8,
    distanceKm: 4.2,
    estimatedMinutes: 23,
    elevationProfile: <double>[
      0.2, 0.25, 0.22, 0.30, 0.28, 0.24, 0.20,
    ],
  ),
  AlmatyRoute(
    id: 'astana-yesil',
    city: KzCity.astana,
    nameRu: 'Набережная Есиля',
    nameEn: 'Yesil Embankment',
    descriptionRu: 'Маршрут вдоль реки Есиль от Центрального парка к мосту Атырау',
    descriptionEn: 'Scenic riverside route along the Yesil River',
    color: Color(0xFFFF8B3D),
    waypoints: <LatLng>[
      LatLng(51.1582, 71.4150),
      LatLng(51.1565, 71.4245),
      LatLng(51.1538, 71.4340),
      LatLng(51.1502, 71.4425),
      LatLng(51.1458, 71.4510),
    ],
    elevationGainMeters: 18,
    distanceKm: 7.5,
    estimatedMinutes: 42,
    elevationProfile: <double>[
      0.1, 0.18, 0.25, 0.32, 0.28, 0.35, 0.22, 0.15, 0.1,
    ],
  ),

  // ── Shymkent ──────────────────────────────────────────────────────────────
  AlmatyRoute(
    id: 'shymkent-dendropark',
    city: KzCity.shymkent,
    nameRu: 'Дендропарк',
    nameEn: 'Dendropark',
    descriptionRu: 'Зелёный маршрут по ул. Байдибек би в тени деревьев',
    descriptionEn: 'Shaded green park loop along Baidibek Bi ave',
    color: Color(0xFFFC4C02),
    waypoints: <LatLng>[
      LatLng(42.3530, 69.6210),
      LatLng(42.3572, 69.6245),
      LatLng(42.3560, 69.6315),
      LatLng(42.3508, 69.6300),
      LatLng(42.3498, 69.6225),
      LatLng(42.3530, 69.6210),
    ],
    elevationGainMeters: 42,
    distanceKm: 4.5,
    estimatedMinutes: 26,
    elevationProfile: <double>[
      0.1, 0.30, 0.55, 0.78, 1.0, 0.72, 0.45, 0.22, 0.1,
    ],
  ),
  AlmatyRoute(
    id: 'shymkent-central-park',
    city: KzCity.shymkent,
    nameRu: 'Центральный парк',
    nameEn: 'Central Park',
    descriptionRu: 'Городской круг рядом с пр. Тауке хана для утренней пробежки',
    descriptionEn: 'City park loop near Tauke Khan avenue',
    color: Color(0xFFFF6B35),
    waypoints: <LatLng>[
      LatLng(42.3175, 69.5915),
      LatLng(42.3178, 69.5975),
      LatLng(42.3138, 69.5978),
      LatLng(42.3135, 69.5918),
      LatLng(42.3175, 69.5915),
    ],
    elevationGainMeters: 20,
    distanceKm: 3.2,
    estimatedMinutes: 19,
    elevationProfile: <double>[
      0.15, 0.35, 0.50, 0.45, 0.30, 0.20, 0.15,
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
    waypoints: <LatLng>[
      LatLng(42.3620, 69.6105),
      LatLng(42.3652, 69.6155),
      LatLng(42.3638, 69.6215),
      LatLng(42.3595, 69.6195),
      LatLng(42.3590, 69.6125),
      LatLng(42.3620, 69.6105),
    ],
    elevationGainMeters: 28,
    distanceKm: 5.8,
    estimatedMinutes: 33,
    elevationProfile: <double>[
      0.1, 0.22, 0.40, 0.60, 0.50, 0.35, 0.20, 0.1,
    ],
  ),
];

List<AlmatyRoute> routesForCity(KzCity city) =>
    kzRoutes.where((r) => r.city == city).toList(growable: false);

List<AlmatyRoute> get almatyRoutes => routesForCity(KzCity.almaty);
